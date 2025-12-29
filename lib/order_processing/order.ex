defmodule OrderProcessing.Order do
  @moduledoc """
  Defines the Order structure and related functions.
  """

  @type status :: :pending | :processing | :completed | :failed

  @type t :: %__MODULE__{
          id: String.t(),
          user_id: String.t(),
          amount: float(),
          status: status(),
          created_at: DateTime.t()
        }

  defstruct [:id, :user_id, :amount, :status, :created_at]

  @doc """
  Creates a new order with pending status. Acts as a constructor generally.
  """
  def new(attrs) do
    %__MODULE__{
      id: attrs[:id] || generate_id(),
      user_id: attrs[:user_id],
      amount: attrs[:amount],
      status: :pending,
      created_at: DateTime.utc_now()
    }
  end

  @doc """
  Updates the status of an order. Ensure enforces the valid states only
  """
  def update_status(order, new_status) when new_status in [:pending, :processing, :completed, :failed] do
    %{order | status: new_status}
  end

  def update_status(order, _new_status), do: order

  defp generate_id do
    :crypto.strong_rand_bytes(16)
    |> Base.encode16(case: :lower)
  end
end