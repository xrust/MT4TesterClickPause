# MT4TesterClickPause

An MT4 Expert Advisor that does not trade: a **click on the visual Strategy Tester chart pauses the test**, so you can stop it and then work on the chart; or a double click pauses and resumes it.

An EA running inside the MT4 tester gets no chart events (and is frozen while paused), so this one runs on an **ordinary live chart** instead. It watches the left mouse button through `user32.dll` and, when you click the tester chart window, sends the Pause key. It reads the tester state from the text of the tester's own pause button (`| |` running, `>>` paused), so in the default mode a click never restarts a paused test.

## Use

1. **No compiling needed:** put the ready-made `TesterClickPause.ex4` from this repository into `MQL4\Experts\` of your terminal (*File - Open Data Folder*) and restart the terminal or refresh the Navigator. Or, if you prefer to build it yourself, put `TesterClickPause.mq4` there and compile it in MetaEditor.
2. Allow DLL imports (*Tools - Options - Expert Advisors*, and in the EA properties).
3. Attach the EA to any normal chart (not to the tester).
4. Start a test with **Visualization**. Click the tester chart: pause. Resume with the tester button (or use the double click mode).

## Inputs

- `TitlePart` - text in the tester chart window title (default `visual`). If the window is not found, the log lists the terminal windows.
- `PauseMethod` - how the Pause key is sent; try another one if the default does not work.
- `ClickMode` - `MODE_PAUSE_ONLY` (default): a click pauses a running tester and does nothing while it is paused; `MODE_DOUBLE_TOGGLE`: a double click pauses and resumes.
- `DoubleClickMs` - time between the two clicks (0 = the system double click time).
- `ClickGapMs`, `MoveTol` - pause between toggles, and drag / double-click position tolerance, px.
- `Diag` - show the state on the chart.

Windows only. GPL-3.0, see `LICENSE`.
