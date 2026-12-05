"use client";
import { useId, useMemo, useRef, useState } from "react";

const normalize = (value: string) => value
  .replace(/[يى]/g, "ی").replace(/ك/g, "ک").replace(/[\u200c\u064b-\u065f]/g, "")
  .replace(/\s+/g, " ").trim().toLowerCase();

/** A dropdown you can type into to search its options; only listed options can be chosen. */
export function SearchCombobox({ label, value, options, onChange, placeholder, emptyLabel, name, disabled }: {
  label: string; value: string; options: string[]; onChange: (value: string) => void;
  placeholder?: string; emptyLabel?: string; name?: string; disabled?: boolean;
}) {
  const id = useId();
  const [open, setOpen] = useState(false);
  const [query, setQuery] = useState("");
  const [active, setActive] = useState(0);
  const box = useRef<HTMLDivElement>(null);
  const words = normalize(query).split(" ").filter(Boolean);
  const filtered = useMemo(() => options.filter(o => words.every(w => normalize(o).includes(w))), [options, query]); // eslint-disable-line react-hooks/exhaustive-deps
  const list = emptyLabel ? ["", ...filtered] : filtered;
  const choose = (option: string) => { onChange(option); setOpen(false); setQuery(""); };
  return <div className="search-combobox" ref={box} onBlur={event => { if (!box.current?.contains(event.relatedTarget as Node)) { setOpen(false); setQuery(""); } }}>
    <label htmlFor={`${id}-input`}>{label}</label>
    {name && <input type="hidden" name={name} value={value} />}
    <input id={`${id}-input`} role="combobox" aria-expanded={open} aria-controls={`${id}-list`} aria-autocomplete="list" autoComplete="off" disabled={disabled}
      value={open ? query : value} placeholder={value || placeholder || emptyLabel}
      onFocus={() => { setOpen(true); setActive(0); }} onClick={() => setOpen(true)}
      onChange={event => { setQuery(event.target.value); setOpen(true); setActive(0); }}
      onKeyDown={event => {
        if (event.key === "ArrowDown") { event.preventDefault(); setOpen(true); setActive(a => Math.min(a + 1, list.length - 1)); }
        else if (event.key === "ArrowUp") { event.preventDefault(); setActive(a => Math.max(a - 1, 0)); }
        else if (event.key === "Enter" && open) { event.preventDefault(); if (list[active] !== undefined) choose(list[active]); }
        else if (event.key === "Escape") { setOpen(false); setQuery(""); }
      }} />
    {open && <ul className="search-combobox-list" id={`${id}-list`} role="listbox">
      {list.length === 0 && <li className="search-combobox-empty">موردی پیدا نشد</li>}
      {list.map((option, index) => <li key={option || "__all"} role="option" aria-selected={option === value} tabIndex={-1}
        className={index === active ? "is-active" : undefined}
        onMouseDown={event => event.preventDefault()} onClick={() => choose(option)}>{option || emptyLabel}</li>)}
    </ul>}
  </div>;
}
