defmodule RodarPython.EngineTest do
  use ExUnit.Case, async: true

  describe "eval/2" do
    test "returns {:error, :not_implemented} for now" do
      assert {:error, :not_implemented} = RodarPython.Engine.eval("1 + 1", %{})
    end

    test "accepts script and bindings arguments" do
      assert {:error, :not_implemented} =
               RodarPython.Engine.eval("result = x + 1", %{"x" => 42})
    end
  end
end
