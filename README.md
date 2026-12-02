# Downlogger (KDE Plasma 5 Widget)

A lightweight KDE Plasma 5 widget for quickly logging negative mood moments with two optional checkboxes (`Mental` and `Inebriated` by default) and an optional multi-line note, saved as JSON Lines (`.jsonl`).

## Features

- **Fast logging**: Open from your panel or desktop, optionally check **Mental** and/or **Inebriated**, optionally write a multi-line note (`Ctrl+Enter` to save), and save in one click.
- **Empty notes allowed**: Log a moment with just a click or checkboxes when you don't want to type.
- **JSONL persistence**: Appends one JSON object per line to `~/.local/share/downlogger/entries.jsonl` (configurable).
- **Today counter & recent entries**: Shows today's logged count on the panel badge/header and lets you toggle the most recent entries inside the widget.
- **Customizable**: Configure checkbox labels, log file path, recent entry count, and auto-close-on-save behavior in widget settings.

## Installation

```bash
./install.sh
```

Or manually with `kpackagetool5`:

```bash
kpackagetool5 --type Plasma/Applet --install /opt/downlogger
```

To preview/test in a standalone window:

```bash
plasmawindowed org.kde.downlogger
```

## Entry Format (`entries.jsonl`)

```json
{"timestamp": "2026-12-02T21:10:00+03:00", "mood": "negative", "checkbox1": {"label": "Mental", "checked": true}, "checkbox2": {"label": "Inebriated", "checked": false}, "note": "Overwhelmed\nNeed rest"}
```

## Running Tests

```bash
python3 -m unittest discover -s tests
```
