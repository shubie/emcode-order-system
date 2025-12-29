defmodule OrderProcessingTest do
  use ExUnit.Case
  alias OrderProcessing.{Order, OrderStore}

  setup do
    OrderStore.clear_all()
    :ok
  end

  describe "Order Creation" do
    test "creates a new order with correct fields" do
      order = Order.new(%{
        user_id: "user123",
        amount: 99.99
      })
      
      assert order.user_id == "user123"
      assert order.amount == 99.99
      assert order.status == :pending
      assert order.id != nil
      assert order.created_at != nil
    end

    test "uses provided ID if given" do
      order = Order.new(%{
        id: "custom_id",
        user_id: "user123",
        amount: 99.99
      })
      
      assert order.id == "custom_id"
    end
  end

  describe "Order Submission" do
    test "successfully submits a new order" do
      {:ok, order} = OrderProcessing.submit_order(%{
        user_id: "user123",
        amount: 99.99
      })
      
      assert order.status == :pending
      assert {:ok, stored_order} = OrderProcessing.get_order(order.id)
      assert stored_order.id == order.id
    end

    test "prevents duplicate order submission" do
      {:ok, _order} = OrderProcessing.submit_order(%{
        id: "order123",
        user_id: "user123",
        amount: 99.99
      })
      
      assert {:error, :duplicate} = OrderProcessing.submit_order(%{
        id: "order123",
        user_id: "user456",
        amount: 199.99
      })
    end
  end

  describe "Order Retrieval" do
    test "retrieves order by ID" do
      {:ok, order} = OrderProcessing.submit_order(%{
        user_id: "user123",
        amount: 99.99
      })
      
      {:ok, retrieved} = OrderProcessing.get_order(order.id)
      assert retrieved.id == order.id
      assert retrieved.user_id == order.user_id
    end

    test "returns error for non-existent order" do
      assert {:error, :not_found} = OrderProcessing.get_order("non_existent")
    end

    test "lists all orders" do
      {:ok, order1} = OrderProcessing.submit_order(%{user_id: "user1", amount: 10.0})
      {:ok, order2} = OrderProcessing.submit_order(%{user_id: "user2", amount: 20.0})
      
      orders = OrderProcessing.list_orders()
      order_ids = Enum.map(orders, & &1.id)
      
      assert length(orders) == 2
      assert order1.id in order_ids
      assert order2.id in order_ids
    end

    test "filters orders by status" do
      {:ok, order1} = OrderProcessing.submit_order(%{user_id: "user1", amount: 10.0})
      {:ok, order2} = OrderProcessing.submit_order(%{user_id: "user2", amount: 20.0})
      
      OrderStore.update_order_status(order1.id, :completed)
      
      pending_orders = OrderProcessing.list_orders_by_status(:pending)
      completed_orders = OrderProcessing.list_orders_by_status(:completed)
      
      assert length(pending_orders) == 1
      assert hd(pending_orders).id == order2.id
      
      assert length(completed_orders) == 1
      assert hd(completed_orders).id == order1.id
    end
  end

  describe "Status Updates" do
    test "updates order status correctly" do
      {:ok, order} = OrderProcessing.submit_order(%{
        user_id: "user123",
        amount: 99.99
      })
      
      assert order.status == :pending
      
      {:ok, updated} = OrderStore.update_order_status(order.id, :processing)
      assert updated.status == :processing
      
      {:ok, updated} = OrderStore.update_order_status(order.id, :completed)
      assert updated.status == :completed
    end
  end
end