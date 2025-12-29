defmodule OrderProcessing.OrderStore do
  @moduledoc """
  Manages order storage and retrieval using ETS for concurrent access.
  """
  use GenServer
  alias OrderProcessing.Order

  @table_name :orders_table

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    :ets.new(@table_name, [:set, :public, :named_table, read_concurrency: true, write_concurrency: true])
    {:ok, %{}}
  end

  @doc """
  Stores an order. Returns {:error, :duplicate} if order already exists.
  """
  def store_order(%Order{id: id} = order) do
    case :ets.insert_new(@table_name, {id, order}) do
      true -> {:ok, order}
      false -> {:error, :duplicate}
    end
  end

  @doc """
  Retrieves an order by ID.
  """
  def get_order(id) do
    case :ets.lookup(@table_name, id) do
      [{^id, order}] -> {:ok, order}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Updates an order's status atomically.
  """
  def update_order_status(id, new_status) do
    case get_order(id) do
      {:ok, order} ->
        updated_order = Order.update_status(order, new_status)
        :ets.insert(@table_name, {id, updated_order})
        {:ok, updated_order}
      error ->
        error
    end
  end

  @doc """
  Gets all orders with a specific status.
  """
  def get_orders_by_status(status) do
    :ets.foldl(
      fn {_id, order}, acc ->
        if order.status == status, do: [order | acc], else: acc
      end,
      [],
      @table_name
    )
  end

  @doc """
  Gets all orders.
  """
  def get_all_orders do
    :ets.foldl(
      fn {_id, order}, acc -> [order | acc] end,
      [],
      @table_name
    )
  end

  @doc """
  Clears all orders (useful for testing).
  """
  def clear_all do
    :ets.delete_all_objects(@table_name)
    :ok
  end
end