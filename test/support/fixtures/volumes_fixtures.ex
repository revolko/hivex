defmodule Hivex.VolumesFixtures do
  @moduledoc """
  This module defines test helpers for creating
  entities via the `Hivex.Volumes` context.
  """

  @doc """
  Generate a volume.
  """
  def volume_fixture(scope, attrs \\ %{}) do
    unique = System.unique_integer([:positive])

    attrs =
      Enum.into(attrs, %{
        name: "name_#{unique}"
      })

    {:ok, volume} = Hivex.Volumes.create_volume(scope, attrs)
    volume
  end
end
