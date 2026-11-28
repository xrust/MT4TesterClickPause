# MT4TesterClickPause

An MT4 Expert Advisor that does not trade: a **click on the visual Strategy Tester chart pauses / resumes the test**.

An EA running inside the MT4 tester gets no chart events (and is frozen while paused), so this one runs on an **ordinary live chart** instead. It watches the left mouse button through `user32.dll` and, when you click on the tester chart window, sends the Pause key.

## Use

1. Put `TesterClickPause.mq4` into `MQL4\Experts\` and compile it.
2. Allow DLL imports (*Tools - Options - Expert Advisors*, and in the EA properties).
3. Attach the EA to any normal chart (not to the tester).
4. Start a test with **Visualization**. Click on the tester chart: pause. Click again: resume.

## Inputs

- `TitlePart` - text in the tester chart window title (default `visual`). If the window is not found, the log lists the terminal windows.
- `PauseMethod` - how the Pause key is sent; try another one if the default does not work.
- `ClickGapMs`, `MoveTol` - click debounce and drag tolerance.
- `Diag` - show the state on the chart.

Windows only. GPL-3.0, see `LICENSE`.
