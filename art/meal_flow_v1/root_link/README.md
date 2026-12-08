# Albi Must Eat · Root link and backup mouth

Three native transparent atlases for nearest-neighbor rendering at the fixed 50° camera.

- **Root link:** 64×24 splice cells. Place the pivot (32,12) on a horizontal
  link break. End anchors are (0,12) and (63,12). Use the linked pose before
  damage, run eight sever poses, then hold pose 7 until the game reconnects
  the link. Use the eight reconnect poses when a valid link is restored.
  The art is a horizontal splice. For an arbitrary curved route, anchor the
  severed ends to the existing route and draw the pulse along that route.
- **Supply pulse:** 12×9 cells. Move along the connected path using gameplay
  data. At a cut, stop at the near edge and optionally play poses 6 and 7.
  Let the next pulse cross after gameplay confirms reconnection.
- **Backup mouth:** 44×36 cells. Play the 16 poses once per meal and settle
  on pose 0. Center the planted base at (22,30). The jaw plates and leaves
  move through opening, bite, chew, gulp, and settle. Use the authored mouth
  targets from atlas_regions.json while staging prey. Pose 8 is the visual
  swallow marker. Gameplay owns meal validation, timing, and payout.

The preview stages the same short route before and after a break, with one
roach handled locally while the backup mouth is cut off. The flower-maw art
is based on the earlier orange-leaf mouth concept. Output is art only.
It does not implement the proposed 50% backup-mouth efficiency.
