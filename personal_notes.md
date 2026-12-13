### Choosing target for swapping in crowds

- when enemies are crowded, it becomes difficult to select the target
- use scrollwheel to choose between targets. 
- don't use line of sight to select enemies.
- use slo mo for convenience

### Avoiding accidental non-tainted selections

- In the heat of the game, the player might accidentally target a non-tainted
  enemy thinking its tainted. 
- There's no way to differentiate between the swapping of tainted and
  non-tainted enemies input-wise

Solution:

- Pop a confirm box. Inputting the swap button confirms it.
- Pressing Esc, or scrolling or clicking NO in the confirm box does otherwise
