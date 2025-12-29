# Order Processing System

This is my implementations of a concurrent order-processing service built with Elixir. Orders are accepted quickly, persisted in an in-memory store (ETS), and dispatched to RabbitMQ for asynchronous processing by multiple consumers.

I kept the design intentionally small and OTP-native: a `DynamicSupervisor` manages a runtime-scalable consumer pool, and a `Registry` provides stable naming for consumers.

Reliability considerations:
- RabbitMQ acknowledgements are used to avoid losing messages.
- Consumers are supervised so a crashing worker does not stop the pipeline.
- Duplicate submissions are rejected at insert-time.

Notes:
- ETS is in-memory, so order state does not survive an application restart.
- RabbitMQ delivery is at-least-once; the system is designed so duplicate deliveries do not corrupt order status.


## Features

The following features I put in place to ensure the system is fault tolerant and high performance as requested on the requirements:
- **Asynchronous Order Processing**: The orders are processed asynchronously without blocking submission
- **Multiple Concurrent Consumers**: The system must supports multiple workers processing orders in parallel
- **Fault Tolerance**: System continues processing even when individual consumers fail
- **Duplicate Prevention**: Ensures no duplicate orders are created or processed
- **Status Tracking**: Accurate order status tracking under high concurrency
- **High Performance**: It should perform under heavy load and handle thousands of concurrent orders efficiently

## System Architecture

### Core Components

1. **Order Module**: A module that represents orders with id, user_id, amount, status, and timestamps
2. **OrderStore**: Thread-safe storage using ETS for concurrent access implemented using a Genserver
3. **QueueManager**: This manages RabbitMQ connections for reliable message queuing
4. **OrderConsumer**: A Worker processes that consume and process orders
5. **ConsumerSupervisor**: Dynamic supervisor managing consumer lifecycle to ensure fault tolerance.

### Concurrency & Reliability Approach

**Concurrency Strategy:**
- Uses RabbitMQ for reliable message queuing and distribution
- Multiple consumer processes work independently in parallel
- ETS provides concurrent read/write access to order data
- Registry tracks active consumers for monitoring

**Reliability Features:**
- Message acknowledgment ensures no order loss
- Supervisor restarts failed consumers automatically
- Atomic status updates prevent race conditions
- Idempotent order submission prevents duplicates
- Graceful error handling with proper logging

## Prerequisites

- Erlang 22.3.4.27
- Elixir 1.9.4 (OTP 22)
- RabbitMQ running locally (default port 5672)

Prefer using `asdf` to manage Erlang/Elixir. The project includes a `.tool-versions` file at the repo root.

## Installation

1. Clone the repository:
```bash
git clone <repository-url>
cd order_processing
```

2. Install dependencies:
```bash
mix deps.get
```

3. Ensure RabbitMQ is running:
```bash
# On macOS with Homebrew
brew services start rabbitmq

# Or with Docker
docker run -d --name rabbitmq -p 5672:5672 -p 15672:15672 rabbitmq:3-management
```

## Running the System

### Option A: Local (mix)

1. Start the application:
```bash
iex -S mix
```

2. Start consumer workers:
```elixir
# Start 5 consumers (default)
OrderProcessing.start_consumers()

# Or specify the number of consumers
OrderProcessing.start_consumers(10)
```

3. Submit orders:
```elixir
{:ok, order} = OrderProcessing.submit_order(%{
  user_id: "user123",
  amount: 99.99
})
```

4. Check order status:
```elixir
{:ok, order} = OrderProcessing.get_order(order.id)
```

5. List orders by status:
```elixir
OrderProcessing.list_orders_by_status(:completed)
OrderProcessing.list_orders_by_status(:pending)
```

### Option B: Docker Compose (no local Erlang/Elixir)

This option allows you to run the entire system (Application + RabbitMQ) without installing Erlang or Elixir locally.

**Prerequisites:**
- Docker Desktop installed and running.

**1. Start the System**
Build the container and start RabbitMQ + the app in the background:
```bash
docker compose up -d --build
```
*Note: The app container runs `mix run --no-halt` but does not auto-start consumers. You will control it via an interactive shell.*

**2. Access RabbitMQ Dashboard**
- URL: http://localhost:15672
- Credentials: `guest` / `guest`

**3. Interactive Mode (IEx)**
To interact with the running system, launch an IEx shell inside the app container:
```bash
docker compose run --rm app iex -S mix
```

Inside the IEx shell:
```elixir
# 1. Start consumers
OrderProcessing.start_consumers(5)

# 2. Submit an order
{:ok, order} = OrderProcessing.submit_order(%{user_id: "docker_user", amount: 50.0})

# 3. Check status
OrderProcessing.list_orders_by_status(:completed)
```
*Exit IEx by pressing `Ctrl+C` twice.*

**4. Running Tests in Docker**
Run the full test suite inside the container:
```bash
docker compose run --rm app mix test
```

Run only the heavy load test:
```bash
docker compose run --rm app mix test --only load
```

**5. Cleanup**
Stop containers and remove volumes (clears RabbitMQ data):
```bash
docker compose down -v
```

## Running Tests

### Run all tests:
```bash
mix test
```

### Run only unit tests:
```bash
mix test --exclude integration
```

### Run integration tests:
```bash
mix test --only integration
```

### Run load tests (takes ~35 seconds):
```bash
mix test --only load
```

## API Reference

### OrderProcessing Module
The order processing module is the main API for interacting with the system. It provides functions for submitting orders, retrieving orders, listing orders, and managing consumers.
- `submit_order/1` - Submit a new order for processing
- `get_order/1` - Retrieve an order by ID
- `list_orders/0` - List all orders
- `list_orders_by_status/1` - List orders by status
- `start_consumers/1` - Start consumer workers
- `stop_consumers/0` - Stop all consumers
- `consumer_count/0` - Get active consumer count
- `clear_all_orders/0` - Clear all orders (for testing)

## Configuration

RabbitMQ connection can be configured via environment variables:

```bash
export RABBITMQ_HOST=localhost
export RABBITMQ_PORT=5672
```

Or in config files:

```elixir
config :order_processing,
  rabbitmq_host: "localhost",
  rabbitmq_port: 5672
```

## Performance

- Each order processes in ~300ms (simulated) with a single consumer
- With 10 consumers: ~30-35 orders/second throughput 
- Successfully tested with 1000+ concurrent orders
- Memory efficient using ETS for storage
- Low latency order submission (non-blocking)

## Error Handling

- Failed consumers are automatically restarted
- Orders that fail processing are marked as `:failed`
- Duplicate submissions return `{:error, :duplicate}` tuple
- Connection failures are logged and retried
- No order loss even under system failures

## Monitoring

```elixir
# Check system status
OrderProcessing.consumer_count()  # Active consumers
OrderProcessing.list_orders_by_status(:processing)  # In-progress orders
OrderProcessing.list_orders_by_status(:failed)  # Failed orders
```

## License

MIT

