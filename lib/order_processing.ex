defmodule OrderProcessing do
  @moduledoc """
  Main API for the Order Processing System.
  """
  alias OrderProcessing.{Order, OrderStore, QueueManager, ConsumerSupervisor}
  require Logger

  @doc """
  Submits a new order for processing.
  Returns {:ok, order} or {:error, :duplicate} if order already exists.
  """
  def submit_order(attrs) do
    order = Order.new(attrs)
    
    case OrderStore.store_order(order) do
      {:ok, order} ->
        QueueManager.publish_order(order.id)
        Logger.info("Order #{order.id} submitted successfully")
        {:ok, order}
      {:error, :duplicate} = error ->
        Logger.warn("Duplicate order submission attempted for ID: #{attrs[:id]}")
        error
    end
  end

  @doc """
  Gets an order by ID.
  """
  def get_order(order_id) do
    OrderStore.get_order(order_id)
  end

  @doc """
  Gets all orders.
  """
  def list_orders do
    OrderStore.get_all_orders()
  end

  @doc """
  Gets orders by status.
  """
  def list_orders_by_status(status) when status in [:pending, :processing, :completed, :failed] do
    OrderStore.get_orders_by_status(status)
  end

  @doc """
  Starts consumer workers.
  """
  def start_consumers(count \\ 5) do
    ConsumerSupervisor.start_consumers(count)
  end

  @doc """
  Stops all consumer workers.
  """
  def stop_consumers do
    ConsumerSupervisor.stop_all_consumers()
  end

  @doc """
  Gets the current number of active consumers.
  """
  def consumer_count do
    ConsumerSupervisor.consumer_count()
  end

  @doc """
  Clears all orders (useful for testing).
  """
  def clear_all_orders do
    OrderStore.clear_all()
  end
end
