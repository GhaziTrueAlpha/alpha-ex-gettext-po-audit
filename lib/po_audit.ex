defmodule PoAudit do
  @moduledoc false

  def parse(content) do
    state = %{entries: [], current: nil, last_field: nil, errors: []}

    state =
      content
      |> String.replace("\r\n", "\n")
      |> String.split("\n")
      |> Enum.with_index(1)
      |> Enum.reduce(state, fn {raw, idx}, st -> parse_line(String.trim(raw), idx, st) end)
      |> flush_entry()

    %{entries: Enum.reverse(state.entries), errors: Enum.reverse(state.errors)}
  end

  defp blank_entry(line) do
    %{line: line, msgid: "", msgstr: nil, has_msgid: false}
  end

  defp parse_line("", _idx, st), do: flush_entry(st)
  defp parse_line("#" <> _, _idx, st), do: st

  defp parse_line(line, idx, st) do
    cond do
      String.starts_with?(line, "msgid ") ->
        st = flush_if_msgid(st, idx)

        case decode_quoted(after_prefix(line, "msgid ")) do
          {:ok, value} ->
            current = st.current || blank_entry(idx)
            %{st | current: %{current | msgid: value, has_msgid: true, line: idx}}

          {:error, reason} ->
            add_error(st, idx, reason)
        end

      String.starts_with?(line, "msgstr ") ->
        case decode_quoted(after_prefix(line, "msgstr ")) do
          {:ok, value} ->
            current = st.current || blank_entry(idx)
            %{st | current: %{current | msgstr: value}}

          {:error, reason} ->
            add_error(st, idx, reason)
        end

      true ->
        add_error(st, idx, "unrecognized directive: " <> line)
    end
  end

  defp flush_if_msgid(%{current: %{has_msgid: true}} = st, idx) do
    st = flush_entry(st)
    %{st | current: blank_entry(idx)}
  end

  defp flush_if_msgid(st, _idx), do: st

  defp flush_entry(%{current: nil} = st), do: %{st | last_field: nil}

  defp flush_entry(%{current: %{has_msgid: false}} = st), do: %{st | current: nil, last_field: nil}

  defp flush_entry(st) do
    entry = Map.delete(st.current, :has_msgid)
    %{st | entries: [entry | st.entries], current: nil, last_field: nil}
  end

  defp add_error(st, idx, message) do
    %{st | errors: [%{line: idx, message: message} | st.errors]}
  end

  defp after_prefix(line, prefix) do
    line |> String.replace_prefix(prefix, "") |> String.trim()
  end

  defp decode_quoted(raw) do
    value = String.trim(raw)

    if String.starts_with?(value, "\"") and String.ends_with?(value, "\"") and byte_size(value) >= 2 do
      {:ok, String.slice(value, 1, String.length(value) - 2)}
    else
      {:error, "expected a quoted string"}
    end
  end
end
