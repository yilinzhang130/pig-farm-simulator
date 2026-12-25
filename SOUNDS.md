# Sounds and music

Every sound in the game is cut from a real recording. Thank you to the people who made them and gave them away.

All 28 recordings are in the public domain ([Creative Commons Zero](https://creativecommons.org/publicdomain/zero/1.0/)), so you may use them for anything, with or without credit. `tools/recordings.txt` says which part of each one the game uses, and `tools/sounds.sh` cuts, softens and levels them.

| In the game | Recording | Made by | From | Name in `recordings.txt` |
|---|---|---|---|---|
| Grunts | Pig - Grunt 1 - 96kHz | JarredGibb | [Freesound](https://freesound.org/s/233169/) | fs233169 |
| Grunts | Pig - Grunt 2 - 96kHz | JarredGibb | [Freesound](https://freesound.org/s/233170/) | fs233170 |
| Grunts | Pig - Grunt 3 - 96kHz | JarredGibb | [Freesound](https://freesound.org/s/233171/) | fs233171 |
| Grunts | Pig - Grunt 5 (deep) - 96kHz | JarredGibb | [Freesound](https://freesound.org/s/233173/) | fs233173 |
| Small squeals | Pig - Grunt and Squeal 3 - 96kHz | JarredGibb | [Freesound](https://freesound.org/s/233176/) | fs233176 |
| Small squeals | Pig - Grunt and Squeal 4 - 96kHz | JarredGibb | [Freesound](https://freesound.org/s/233177/) | fs233177 |
| Snorts | Pig - Snort 7 - 96kHz | JarredGibb | [Freesound](https://freesound.org/s/233164/) | fs233164 |
| Snorts | Pig - Snort 6 - 96kHz | JarredGibb | [Freesound](https://freesound.org/s/233165/) | fs233165 |
| Sleeping pigs | Pig - Multiple Breaths 1 - 96kHz | JarredGibb | [Freesound](https://freesound.org/s/233186/) | fs233186 |
| Eating | Pig - Chewing 2 - 96kHz | JarredGibb | [Freesound](https://freesound.org/s/233168/) | fs233168 |
| A nursing mother | Pig grunts | Wigglesworth | [Freesound](https://freesound.org/s/767229/) | fs767229 |
| Grunts | Pig_Breath_And_Grunt_03 | wwstudioswastaken | [Freesound](https://freesound.org/s/620078/) | fs620078 |
| Sleeping pigs | sleeping_pig_04 | wwstudioswastaken | [Freesound](https://freesound.org/s/624343/) | fs624343 |
| Eating | Big Pig Eating | gibarroule | [Freesound](https://freesound.org/s/365136/) | fs365136 |
| The murmur of a full barn | Pigs in a farm (10 pigs inside a French farm) | felix.blume | [Freesound](https://freesound.org/s/166644/) | fs166644 |
| Rain | Rain on concrete | Joseph Sardin | [BigSoundBank](https://bigsoundbank.com/licenses.html) | bsb1289 |
| Country birds | Countryside | Joseph Sardin | [BigSoundBank](https://bigsoundbank.com/licenses.html) | bsb0097 |
| Country birds | Birds waking #2 | Joseph Sardin | [BigSoundBank](https://bigsoundbank.com/licenses.html) | bsb0935 |
| Thunder | Thunder #4 | Joseph Sardin | [BigSoundBank](https://bigsoundbank.com/licenses.html) | bsb3115 |
| Building and mending, Building sites | Nail and hammer #1 | Joseph Sardin | [BigSoundBank](https://bigsoundbank.com/licenses.html) | bsb0005 |
| Building sites | Saw | Joseph Sardin | [BigSoundBank](https://bigsoundbank.com/licenses.html) | bsb0016 |
| Cleaning a pen | Dig with a shovel | Joseph Sardin | [BigSoundBank](https://bigsoundbank.com/licenses.html) | bsb1305 |
| Filling the feeder | Metal bucket | Joseph Sardin | [BigSoundBank](https://bigsoundbank.com/licenses.html) | bsb0543 |
| Lorries | Truck maneuvering and unloading | Joseph Sardin | [BigSoundBank](https://bigsoundbank.com/licenses.html) | bsb1449 |
| Meat kitchen | Cutting board, zucchini #1 | Joseph Sardin | [BigSoundBank](https://bigsoundbank.com/licenses.html) | bsb2068 |
| A sale | Coin in cup #1 | Joseph Sardin | [BigSoundBank](https://bigsoundbank.com/licenses.html) | bsb0339 |
| Buttons | Switch desk lamp | Joseph Sardin | [BigSoundBank](https://bigsoundbank.com/licenses.html) | bsb0036 |
| Good news | Chimes "Dream" #8 | Joseph Sardin | [BigSoundBank](https://bigsoundbank.com/licenses.html) | bsb2086 |

Some things are silent on purpose, because we found no good free recording, or only noise: piglets, coughing pigs, gates, fans, showers and hoses. If you have recorded any of these on a farm and want to share them, please open an issue.

## Music

| In the game | Piece | Length |
|---|---|---|
| Start screen, and the trailer | Front Porch Morning | 1:14, repeats |
| On the farm, now and then | Evening Feed, the same tune played slowly | 1:41, repeats |

Claude, an AI, wrote both pieces for this game. They are part of the game, so its [MIT licence](LICENSE) covers them. The notes are recordings of real instruments, not synthesisers, and all of those recordings are in the public domain (Creative Commons Zero):

| Instrument | Recorded by | From |
|---|---|---|
| Strumstick, harmonica, box drum, shaker | Versilian Studios | [Versilian Community Sample Library](https://github.com/sgossner/VCSL) |
| Upright bass | Versilian Studios | [VSCO 2 Community Edition](https://github.com/sgossner/VSCO-2-CE) |
| Nylon-string guitar | Roberto, FreePats project | [FreePats](https://freepats.zenvoid.org/Guitar/acoustic-guitar.html) |

The button with the note turns only the music off, and the game remembers it. `tools/bake_music.gd` turns the finished pieces into game files.
