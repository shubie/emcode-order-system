defmodule OrderProcessing.ConsumerSupervisor do
  @moduledoc """
  Supervises order consumer workers.
  """
  use DynamicSupervisor

  def start_link(opts \\ []) do
    DynamicSupervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(_opts) do
    DynamicSupervisor.init(strategy: :one_for_one, max_restarts: 5, max_seconds: 10)
  end

  @doc """
  Starts a new consumer worker.
  """
  def start_consumer(id \\ nil) do
    spec = {OrderProcessing.OrderConsumer, id: id || System.unique_integer([:positive])}
    DynamicSupervisor.start_child(__MODULE__, spec)
  end

  @doc """
  Starts multiple consumers.
  """
  def start_consumers(count) when is_integer(count) and count > 0 do
    Enum.map(1..count, fn i ->
      start_consumer(i)
    end)
  end

  @doc """
  Stops all consumers.
  """
  def stop_all_consumers do
    DynamicSupervisor.which_children(__MODULE__)
    |> Enum.each(fn {_, pid, _, _} ->
      DynamicSupervisor.terminate_child(__MODULE__, pid)
    end)
  end

  @doc """
  Gets the current number of active consumers.
  """
  def consumer_count do
    DynamicSupervisor.which_children(__MODULE__)
    |> length()
  end
end