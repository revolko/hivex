defmodule Hivex.Accounts.Scope do
  @moduledoc """
  Defines the scope of the caller to be used throughout the app.

  The `Hivex.Accounts.Scope` allows public interfaces to receive
  information about the caller, such as if the call is initiated from an
  end-user, and if so, which user. Additionally, such a scope can carry fields
  such as "super user" or other privileges for use as authorization, or to
  ensure specific code paths can only be access for a given scope.

  It is useful for logging as well as for scoping pubsub subscriptions and
  broadcasts when a caller subscribes to an interface or performs a particular
  action.

  Feel free to extend the fields on this struct to fit the needs of
  growing application requirements.
  """

  alias Hivex.Accounts.User

  defstruct user: nil, worker: nil

  @doc """
  Creates a scope for the given user.

  Returns nil if no user is given.
  """
  def for_user(%User{} = user) do
    %__MODULE__{user: user}
  end

  def for_user(nil), do: nil

  @doc """
  Creates a scope for the given worker.

  Useful for assigning scope to the channel connection.
  """
  def for_worker(%Hivex.Workers.Worker{} = worker) do
    %__MODULE__{worker: worker}
  end

  @doc """
  Adds worker to the existing scope.
  """
  def put_worker(%__MODULE__{} = scope, %Hivex.Workers.Worker{} = worker) do
    %{scope | worker: worker}
  end
end
