defmodule OrderProcessing.QueueManager do
  @moduledoc """
  Manages RabbitMQ connections and channels for order processing.
  """
  use GenServer
  require Logger

  @exchange "order_exchange"
  @queue "order_queue"
  @routing_key "order.process"

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    case establish_connection() do
      {:ok, conn, chan} ->
        setup_queue(chan)
        {:ok, %{connection: conn, publish_channel: chan}}
      {:error, reason} ->
        Logger.error("Failed to connect to RabbitMQ: #{inspect(reason)}")
        {:ok, %{connection: nil, publish_channel: nil}}
    end
  end

  @doc """
  Publishes an order to the queue for processing.
  """
  def publish_order(order_id) do
    GenServer.call(__MODULE__, {:publish, order_id})
  end

  @doc """
  Opens a dedicated channel for the caller.
  """
  def open_channel do
    GenServer.call(__MODULE__, :open_channel)
  end

  @doc """
  Gets the channel used internally for publishing.
  """
  def get_channel do
    GenServer.call(__MODULE__, :get_channel)
  end

  @doc """
  Purges the order queue.
  """
  def purge_queue do
    GenServer.call(__MODULE__, :purge_queue)
  end

  @impl true
  def handle_call({:publish, _order_id}, _from, %{publish_channel: nil} = state) do
    {:reply, {:error, :no_connection}, state}
  end

  def handle_call({:publish, order_id}, _from, %{publish_channel: channel} = state) do
    payload = Jason.encode!(%{order_id: order_id})
    
    result = AMQP.Basic.publish(
      channel,
      @exchange,
      @routing_key,
      payload,
      persistent: true
    )
    
    {:reply, result, state}
  end

  def handle_call(:open_channel, _from, %{connection: nil} = state) do
    {:reply, {:error, :no_connection}, state}
  end

  def handle_call(:open_channel, _from, %{connection: conn} = state) do
    {:reply, AMQP.Channel.open(conn), state}
  end

  def handle_call(:get_channel, _from, state) do
    {:reply, state.publish_channel, state}
  end

  def handle_call(:purge_queue, _from, %{publish_channel: nil} = state) do
    {:reply, {:error, :no_connection}, state}
  end

  def handle_call(:purge_queue, _from, %{publish_channel: channel} = state) do
    {:reply, AMQP.Queue.purge(channel, @queue), state}
  end

  defp establish_connection do
    try do
      {:ok, conn} = AMQP.Connection.open(
        host: Application.get_env(:order_processing, :rabbitmq_host, "localhost"),
        port: Application.get_env(:order_processing, :rabbitmq_port, 5672)
      )
      {:ok, chan} = AMQP.Channel.open(conn)
      {:ok, conn, chan}
    rescue
      e ->
        {:error, e}
    end
  end

  defp setup_queue(channel) do
    AMQP.Exchange.declare(channel, @exchange, :direct, durable: true)
    {:ok, _} = AMQP.Queue.declare(channel, @queue, durable: true, arguments: [{"x-max-priority", :long, 10}])
    AMQP.Queue.bind(channel, @queue, @exchange, routing_key: @routing_key)
  end

  def queue_name, do: @queue
end