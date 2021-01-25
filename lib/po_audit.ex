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

  defp parse_line("\"" <> _ = line, idx, st) do
    case decode_quoted(line) do
      {:ok, text} ->
        cond do
          st.current == nil or st.last_field == nil ->
            add_error(st, idx, "continuation line without a preceding directive")

          st.last_field == :msgid ->
            %{st | current: %{st.current | msgid: st.current.msgid <> text}}

          st.last_field == :msgstr ->
            %{st | current: %{st.current | msgstr: (st.current.msgstr || "") <> text}}

          true ->
            add_error(st, idx, "continuation line has no target field")
        end

      {:error, reason} ->
        %{add_error(st, idx, reason) | last_field: nil}
    end
  end

  defp parse_line(line, idx, st) do
    cond do
      String.starts_with?(line, "msgid ") ->
        st = flush_if_msgid(st, idx)

        case decode_quoted(after_prefix(line, "msgid ")) do
          {:ok, value} ->
            current = st.current || blank_entry(idx)
            %{st | current: %{current | msgid: value, has_msgid: true, line: idx}, last_field: :msgid}

          {:error, reason} ->
            %{add_error(st, idx, reason) | last_field: nil}
        end

      String.starts_with?(line, "msgstr ") ->
        case decode_quoted(after_prefix(line, "msgstr ")) do
          {:ok, value} ->
            current = st.current || blank_entry(idx)
            %{st | current: %{current | msgstr: value}, last_field: :msgstr}

          {:error, reason} ->
            %{add_error(st, idx, reason) | last_field: nil}
        end

      true ->
        %{add_error(st, idx, "unrecognized directive: " <> line) | last_field: nil}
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

    case value do
      <<"\"", rest::binary>> ->
        if String.ends_with?(rest, "\"") do
          inner = binary_part(rest, 0, byte_size(rest) - 1)
          decode_chars(inner, [])
        else
          {:error, "unterminated quoted string"}
        end

      _ ->
        {:error, "expected a quoted string"}
    end
  end

  defp decode_chars(<<>>, acc), do: {:ok, acc |> Enum.reverse() |> IO.iodata_to_binary()}
  defp decode_chars(<<?\\, ?n, rest::binary>>, acc), do: decode_chars(rest, ["\n" | acc])
  defp decode_chars(<<?\\, ?t, rest::binary>>, acc), do: decode_chars(rest, ["\t" | acc])
  defp decode_chars(<<?\\, ?r, rest::binary>>, acc), do: decode_chars(rest, ["\r" | acc])
  defp decode_chars(<<?\\, ?", rest::binary>>, acc), do: decode_chars(rest, ["\"" | acc])
  defp decode_chars(<<?\\, ?\\, rest::binary>>, acc), do: decode_chars(rest, ["\\" | acc])
  defp decode_chars(<<?\\, c::utf8, rest::binary>>, acc), do: decode_chars(rest, [<<c::utf8>> | acc])
  defp decode_chars(<<c::utf8, rest::binary>>, acc), do: decode_chars(rest, [<<c::utf8>> | acc])
end
