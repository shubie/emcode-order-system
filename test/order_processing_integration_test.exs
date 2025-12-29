defmodule OrderProcessing.IntegrationTest do
  use ExUnit.Case, async: false
  require Logger

  setup do
    OrderProcessing.clear_all_orders()
    OrderProcessing.stop_consumers()
    _ = OrderProcessing.QueueManager.purge_queue()
    :timer.sleep(100)
    :ok
  end

  @tag :integration
  test "processes orders with multiple consumers" do
    # Start 3 consumers
    OrderProcessing.start_consumers(3)
    :timer.sleep(1000)
    
    # Submit 10 orders
    _order_ids = Enum.map(1..10, fn i ->
      {:ok, order} = OrderProcessing.submit_order(%{
        user_id: "user_#{i}",
        amount: Float.round(i * 10.5, 2)
      })
      order.id
    end)
    
    # Wait for processing (300ms per order, but parallel processing)
    :timer.sleep(2000)
    
    # Check that all orders have been processed
    orders = OrderProcessing.list_orders()
    processed_orders = Enum.filter(orders, fn o ->
      o.status in [:completed, :failed]
    end)
    
    assert length(processed_orders) >= 8  # At least 80% should be processed
    
    # Check no orders are stuck in pending
    pending_orders = OrderProcessing.list_orders_by_status(:pending)
    assert length(pending_orders) <= 2  # Allow some tolerance for timing
  end

  @tag :integration
  test "handles concurrent order submissions" do
    OrderProcessing.start_consumers(5)
    :timer.sleep(1000)
    
    # Concurrently submit orders
    tasks = Enum.map(1..50, fn i ->
      Task.async(fn ->
        OrderProcessing.submit_order(%{
          user_id: "concurrent_user_#{i}",
          amount: Float.round(i * 5.0, 2)
        })
      end)
    end)
    
    results = Enum.map(tasks, fn task -> Task.await(task, 5000) end)
    successful_submissions = Enum.filter(results, fn
      {:ok, _} -> true
      _ -> false
    end)
    
    assert length(successful_submissions) == 50
    
    # Wait for processing
    :timer.sleep(5000)
    
    # Verify all orders exist
    all_orders = OrderProcessing.list_orders()
    assert length(all_orders) == 50
  end

  @tag :integration
  test "prevents duplicate order processing" do
    OrderProcessing.start_consumers(3)
    :timer.sleep(1000)
    
    # Submit the same order ID multiple times
    {:ok, _order} = OrderProcessing.submit_order(%{
      id: "duplicate_test",
      user_id: "user1",
      amount: 100.0
    })
    
    # Try to submit again
    result = OrderProcessing.submit_order(%{
      id: "duplicate_test",
      user_id: "user2",
      amount: 200.0
    })
    
    assert result == {:error, :duplicate}
    
    # Verify only one order exists
    {:ok, stored_order} = OrderProcessing.get_order("duplicate_test")
    assert stored_order.user_id == "user1"
    assert stored_order.amount == 100.0
  end

  @tag :integration
  @tag :load
  test "handles heavy load with many consumers" do
    # Start 10 consumers
    OrderProcessing.start_consumers(10)
    :timer.sleep(1000)
    
    # Submit 1000 orders
    Logger.info("Starting heavy load test with 1000 orders")
    
    tasks = Enum.map(1..1000, fn i ->
      Task.async(fn ->
        OrderProcessing.submit_order(%{
          user_id: "load_test_user_#{i}",
          amount: Float.round(:rand.uniform() * 1000, 2)
        })
      end)
    end)
    
    results = Enum.map(tasks, fn task -> Task.await(task, 30000) end)
    successful = Enum.count(results, fn
      {:ok, _} -> true
      _ -> false
    end)
    
    Logger.info("Successfully submitted #{successful} orders")
    assert successful == 1000
    
    # Wait for processing (with 10 consumers, should take ~30 seconds)
    Logger.info("Waiting for orders to be processed...")
    :timer.sleep(35000)
    
    # Check processing results
    all_orders = OrderProcessing.list_orders()
    assert length(all_orders) == 1000
    
    completed = OrderProcessing.list_orders_by_status(:completed)
    failed = OrderProcessing.list_orders_by_status(:failed)
    pending = OrderProcessing.list_orders_by_status(:pending)
    processing = OrderProcessing.list_orders_by_status(:processing)
    
    Logger.info("""
    Processing results:
    - Completed: #{length(completed)}
    - Failed: #{length(failed)}
    - Pending: #{length(pending)}
    - Processing: #{length(processing)}
    """)
    
    # At least 85% should be processed (completed or failed)
    processed_count = length(completed) + length(failed)
    assert processed_count >= 850
    
    # Very few should be stuck in pending or processing
    assert length(pending) + length(processing) <= 150
  end

  @tag :integration
  test "continues processing when consumer fails" do
    OrderProcessing.start_consumers(3)
    :timer.sleep(1000)

    _order_ids = Enum.map(1..20, fn i ->
      {:ok, order} = OrderProcessing.submit_order(%{
        user_id: "resilience_test_#{i}",
        amount: Float.round(i * 7.5, 2)
      })

      order.id
    end)

    children = DynamicSupervisor.which_children(OrderProcessing.ConsumerSupervisor)

    if length(children) > 0 do
      {_, pid, _, _} = hd(children)
      DynamicSupervisor.terminate_child(OrderProcessing.ConsumerSupervisor, pid)
    end

    processed_count =
      wait_until(
        fn ->
          Enum.count(OrderProcessing.list_orders(), fn o -> o.status in [:completed, :failed] end)
        end,
        fn count -> count >= 10 end,
        15_000,
        250
      )

    assert processed_count >= 10
  end

  defp wait_until(value_fun, predicate_fun, timeout_ms, interval_ms) do
    deadline_ms = System.monotonic_time(:millisecond) + timeout_ms
    do_wait_until(value_fun, predicate_fun, deadline_ms, interval_ms)
  end

  defp do_wait_until(value_fun, predicate_fun, deadline_ms, interval_ms) do
    value = value_fun.()

    if predicate_fun.(value) or System.monotonic_time(:millisecond) >= deadline_ms do
      value
    else
      :timer.sleep(interval_ms)
      do_wait_until(value_fun, predicate_fun, deadline_ms, interval_ms)
    end
  end
end