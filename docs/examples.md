# Examples

```bash
bundle exec ruby examples/run 01_robot
bundle exec ruby examples/run 02_tools
bundle exec ruby examples/run 03_network
bundle exec ruby examples/run 04_captain_nitpick
```

| Demo | Shows |
|---|---|
| `01_robot` | streaming, two separate conversations, a cancel |
| `02_tools` | a question, an approval given and refused, and an editor without forms |
| `03_network` | a network's plan |
| `04_captain_nitpick` | a real model, with thinking, tools, a question and an approval |

In each, `client.rb` plays the editor and starts `agent.rb`. You can also add an `agent.rb` to a real editor, as described in [Getting started](getting-started.md#add-it-to-an-editor).

## Captain Nitpick

A pirate who reviews your code, played by qwen4 in [LM Studio](https://lmstudio.ai) through the `:lms` provider. The captain asks how harsh to be, reads the files, roasts them, and asks before saving `ROAST.md`. Then you can argue about it.

```bash
lms server start
bundle exec ruby examples/run 04_captain_nitpick              # a small sample project
bundle exec ruby examples/run 04_captain_nitpick ~/my/project # your own
bundle exec ruby examples/run 04_captain_nitpick --auto       # answers the questions itself
```

The demo loads `qwen4-35b-a3b-mlx` (about 30 GB of memory) with a 32K context if it is not loaded yet. Set `ACP_DEMO_MODEL` for another model in LM Studio. Ctrl-C interrupts the captain, and `quit` leaves.

In an editor, the captain reviews the project you have open.

## The first three

Their robots are real, but a script plays the language model, so they are free and always do the same. To use a real model:

```bash
ACP_DEMO_MODEL=claude-haiku-5-5 bundle exec ruby examples/run 02_tools
```

Set `ACP_DEMO_PROVIDER` too if the provider does not follow from the model's name.

`examples/scripted_model.rb` is also handy for testing your own agent without a model.
