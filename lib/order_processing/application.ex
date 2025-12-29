defmodule OrderProcessing.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      {Registry, keys: :unique, name: OrderProcessing.ConsumerRegistry},
      OrderProcessing.OrderStore,
      OrderProcessing.QueueManager,
      OrderProcessing.ConsumerSupervisor
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: OrderProcessing.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
