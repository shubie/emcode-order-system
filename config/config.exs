use Mix.Config

config :order_processing,
  rabbitmq_host: System.get_env("RABBITMQ_HOST") || "localhost",
  rabbitmq_port: String.to_integer(System.get_env("RABBITMQ_PORT") || "5672")

# Import environment specific config
import_config "#{Mix.env()}.exs"