use Mix.Config

config :logger, level: :warn

config :order_processing,
  rabbitmq_host: "localhost",
  rabbitmq_port: 5672,
  processing_time_ms: 300,
  failure_rate: 0.0