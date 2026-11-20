defmodule PoAudit do
  @moduledoc false

  def parse(content) do
    state = %{
      entries: [],
      current: nil,
      last_field: nil,
      errors: [],
      header: %{},
      nplurals: 2
    }

    state =
      content
      |> String.replace("\r\n", "\n")
      |> String.replace("\r", "\n")
      |> String.split("\n")
      |> Enum.with_index(1)
      |> Enum.reduce(state, fn {raw, idx}, st -> parse_line(String.trim(raw), idx, st) end)
      |> flush_entry()
      |> finish()

    %{entries: state.entries, errors: state.errors, header: state.header, nplurals: state.nplurals}
  end

  defp finish(state) do
    %{state | entries: Enum.reverse(state.entries), errors: Enum.reverse(state.errors)}
  end

  defp blank_entry(line) do
    %{
      line: line,
      msgctxt: nil,
      msgid: "",
      msgid_plural: nil,
      msgstr: nil,
      msgstr_plural: %{},
      flags: [],
      references: [],
      has_msgid: false
    }
  end

  defp parse_line("", _idx, st), do: flush_entry(st)
  defp parse_line("#~" <> _, _idx, st), do: st

  defp parse_line("#," <> flags, idx, st) do
    parsed =
      flags
      |> String.split(",")
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == ""))

    current = st.current || blank_entry(idx)
    %{st | current: %{current | flags: current.flags ++ parsed}}
  end

  defp parse_line("#:" <> refs, idx, st) do
    parsed = String.split(refs, ~r/\s+/, trim: true)
    current = st.current || blank_entry(idx)
    %{st | current: %{current | references: current.references ++ parsed}}
  end

  defp parse_line("#" <> _, _idx, st), do: st
  defp parse_line("\"" <> _ = line, idx, st), do: add_continuation(st, idx, line)

  defp parse_line(line, idx, st) do
    cond do
      String.starts_with?(line, "msgstr[") ->
        case Regex.run(~r/^msgstr\[(\d+)\]\s+(.*)$/, line) do
          [_, digits, raw] -> set_field(st, idx, {:plural, String.to_integer(digits)}, raw)
          _ -> %{add_error(st, idx, "malformed plural directive: " <> line) | last_field: nil}
        end

      String.starts_with?(line, "msgid_plural ") ->
        set_field(st, idx, :msgid_plural, after_prefix(line, "msgid_plural "))

      String.starts_with?(line, "msgid ") ->
        st = flush_if_msgid(st, idx)
        set_field(st, idx, :msgid, after_prefix(line, "msgid "))

      String.starts_with?(line, "msgctxt ") ->
        st = flush_if_msgid(st, idx)
        set_field(st, idx, :msgctxt, after_prefix(line, "msgctxt "))

      String.starts_with?(line, "msgstr ") ->
        set_field(st, idx, :msgstr, after_prefix(line, "msgstr "))

      true ->
        %{add_error(st, idx, "unrecognized directive: " <> line) | last_field: nil}
    end
  end

  defp set_field(st, idx, field, raw) do
    case decode_quoted(raw) do
      {:ok, value} ->
        current = st.current || blank_entry(idx)
        %{st | current: apply_field(current, field, value, idx), last_field: field}

      {:error, reason} ->
        %{add_error(st, idx, reason) | last_field: nil}
    end
  end

  defp apply_field(entry, :msgctxt, value, _idx), do: %{entry | msgctxt: value}
  defp apply_field(entry, :msgid, value, idx), do: %{entry | msgid: value, has_msgid: true, line: idx}
  defp apply_field(entry, :msgid_plural, value, _idx), do: %{entry | msgid_plural: value}
  defp apply_field(entry, :msgstr, value, _idx), do: %{entry | msgstr: value}

  defp apply_field(entry, {:plural, index}, value, _idx) do
    %{entry | msgstr_plural: Map.put(entry.msgstr_plural, index, value)}
  end

  defp add_continuation(st, idx, line) do
    case decode_quoted(line) do
      {:ok, text} ->
        cond do
          st.current == nil or st.last_field == nil ->
            add_error(st, idx, "continuation line without a preceding directive")

          true ->
            %{st | current: append_field(st.current, st.last_field, text)}
        end

      {:error, reason} ->
        %{add_error(st, idx, reason) | last_field: nil}
    end
  end

  defp append_field(entry, :msgctxt, text), do: %{entry | msgctxt: (entry.msgctxt || "") <> text}
  defp append_field(entry, :msgid, text), do: %{entry | msgid: entry.msgid <> text}
  defp append_field(entry, :msgid_plural, text), do: %{entry | msgid_plural: (entry.msgid_plural || "") <> text}
  defp append_field(entry, :msgstr, text), do: %{entry | msgstr: (entry.msgstr || "") <> text}

  defp append_field(entry, {:plural, index}, text) do
    %{entry | msgstr_plural: Map.update(entry.msgstr_plural, index, text, &(&1 <> text))}
  end

  defp flush_if_msgid(%{current: %{has_msgid: true}} = st, idx) do
    st = flush_entry(st)
    %{st | current: blank_entry(idx)}
  end

  defp flush_if_msgid(st, idx) do
    %{st | current: st.current || blank_entry(idx)}
  end

  defp flush_entry(%{current: nil} = st), do: %{st | last_field: nil}
  defp flush_entry(%{current: %{has_msgid: false}} = st), do: %{st | current: nil, last_field: nil}

  defp flush_entry(st) do
    entry = Map.delete(st.current, :has_msgid)

    if header_entry?(entry) do
      header = merge_header(st.header, entry.msgstr || "")

      case nplurals_from(header, st.nplurals) do
        {:ok, nplurals} ->
          %{st | header: header, nplurals: nplurals, current: nil, last_field: nil}

        {:error, message} ->
          %{
            st
            | header: header,
              errors: [%{line: entry.line, message: message} | st.errors],
              current: nil,
              last_field: nil
          }
      end
    else
      %{st | entries: [entry | st.entries], current: nil, last_field: nil}
    end
  end

  defp header_entry?(entry), do: entry.msgid == "" and entry.msgctxt == nil

  defp merge_header(header, msgstr) do
    msgstr
    |> String.split("\n", trim: true)
    |> Enum.reduce(header, fn line, acc ->
      case String.split(line, ":", parts: 2) do
        [key, value] -> Map.put(acc, String.trim(key), String.trim(value))
        _ -> acc
      end
    end)
  end

  defp nplurals_from(header, default) do
    case Map.get(header, "Plural-Forms") do
      nil ->
        {:ok, default}

      value ->
        case Regex.run(~r/nplurals\s*=\s*(\d+)/, value) do
          [_, digits] ->
            nplurals = String.to_integer(digits)

            if nplurals >= 1 and nplurals <= 6 do
              {:ok, nplurals}
            else
              {:error, "Plural-Forms nplurals must be between 1 and 6"}
            end

          _ ->
            {:error, "Plural-Forms header is missing nplurals"}
        end
    end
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
  defp decode_chars(<<?\\>>, _acc), do: {:error, "trailing backslash in quoted string"}

  defp decode_chars(<<?\\, c::utf8, _rest::binary>>, _acc) do
    {:error, "unsupported escape \\" <> <<c::utf8>>}
  end

  defp decode_chars(<<c::utf8, rest::binary>>, acc), do: decode_chars(rest, [<<c::utf8>> | acc])
end
