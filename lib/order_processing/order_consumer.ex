defmodule OrderProcessing.OrderConsumer do
  @moduledoc """
  Consumer worker that processes orders from the queue.
  """
  use GenServer
  require Logger
  alias OrderProcessing.{OrderStore, QueueManager}

  def start_link(opts \\ []) do
    consumer_id = Keyword.get(opts, :id, System.unique_integer([:positive]))
    GenServer.start_link(__MODULE__, consumer_id, name: via_tuple(consumer_id))
  end

  defp via_tuple(id) do
    {:via, Registry, {OrderProcessing.ConsumerRegistry, id}}
  end

  @impl true
  def init(consumer_id) do
    Logger.info("Starting consumer #{consumer_id}")
    send(self(), :consume)
    {:ok, %{id: consumer_id, channel: nil, consumer_tag: nil}}
  end

  @impl true
  def handle_info(:consume, state) do
    case QueueManager.open_channel() do
      {:ok, channel} ->
        {:ok, consumer_tag} =
          AMQP.Basic.consume(
            channel,
            QueueManager.queue_name(),
            self(),
            no_ack: false
          )

        {:noreply, %{state | channel: channel, consumer_tag: consumer_tag}}

      {:error, _reason} ->
        Process.send_after(self(), :consume, 5000)
        {:noreply, state}
    end
  end

  def handle_info({:basic_deliver, payload, meta}, state) do
    Logger.debug("Consumer #{state.id} received message")
    
    case Jason.decode(payload) do
      {:ok, %{"order_id" => order_id}} ->
        process_order(order_id, state.id)
        AMQP.Basic.ack(state.channel, meta.delivery_tag)
      {:error, _reason} ->
        Logger.error("Failed to decode message: #{payload}")
        AMQP.Basic.reject(state.channel, meta.delivery_tag, requeue: false)
    end
    
    {:noreply, state}
  end

  def handle_info({:basic_consume_ok, %{consumer_tag: _consumer_tag}}, state) do
    Logger.info("Consumer #{state.id} registered successfully")
    {:noreply, state}
  end

  def handle_info({:basic_cancel, _}, state) do
    Logger.warn("Consumer #{state.id} was cancelled")
    {:stop, :normal, state}
  end

  def handle_info({:basic_cancel_ok, _}, state) do
    {:noreply, state}
  end

  @impl true
  def terminate(_reason, state) do
    if state.channel do
      _ = AMQP.Channel.close(state.channel)
    end

    :ok
  end

  defp process_order(order_id, consumer_id) do
    Logger.info("Consumer #{consumer_id} processing order #{order_id}")

    processing_time_ms = Application.get_env(:order_processing, :processing_time_ms, 300)
    failure_rate = Application.get_env(:order_processing, :failure_rate, 0.1)

    case OrderStore.get_order(order_id) do
      {:ok, order} ->
        if order.status == :pending do
          OrderStore.update_order_status(order_id, :processing)

          Process.sleep(processing_time_ms)

          if :rand.uniform() <= failure_rate do
            OrderStore.update_order_status(order_id, :failed)
            Logger.warn("Consumer #{consumer_id} failed to process order #{order_id}")
          else
            OrderStore.update_order_status(order_id, :completed)
            Logger.info("Consumer #{consumer_id} completed order #{order_id}")
          end
        else
          Logger.warn("Order #{order_id} already processed with status: #{order.status}")
        end

      {:error, :not_found} ->
        Logger.error("Order #{order_id} not found")
    end
  end
end