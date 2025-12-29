ARG ELIXIR_IMAGE=hexpm/elixir:1.9.4-erlang-22.3.4-debian-buster-20200224
FROM ${ELIXIR_IMAGE}

WORKDIR /app

RUN mix local.hex --force && mix local.rebar --force

COPY mix.exs mix.lock ./
COPY config ./config
RUN mix deps.get && mix deps.compile

COPY lib ./lib
COPY test ./test
RUN mix compile

CMD ["mix", "run", "--no-halt"]