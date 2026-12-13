# PGN and Recent games

Open **Recent games** on Home to browse saved games. Finished games open in
Review; unfinished games played in Mobile Maia can resume. Imported games open
in Review, including games with an unfinished result; to play one on, go to
the last move and use **Continue from here**. Back from Review returns
to the same list position without reloading all the games already shown.
After starting a new game, Back opens Recent at the top.

Each game is one row, as in Lichess's game list: an icon, the title, the date
underneath, and the result on the right, green for a win and red for a loss.
Icons and results stay vertically centered beside the game details.
The result sits in a white box when you played White and a black box when you
played Black; an unfinished game shows a pause icon in its box. Games against
Maia are titled "vs Maia 1500". Their icon shows the time control’s speed
(bullet, blitz, rapid or classical); Unlimited uses the classical icon. Drills
show a target icon. Imported games show an upload icon, the players' names, "Imported"
before the date and the result without a box.

Games played here show the day and time they began; imported games show the
date in their PGN. When a game's PGN has an `Opening` tag, its opening appears
under the date on one line, small and gray, as in Lichess's detailed game list;
every row keeps the same height, with or without an opening. Games played
here from the standard start get `ECO` and `Opening` tags as they are saved,
named from the bundled Lichess openings table, so exports carry them too.
Imported games show their own `Opening` tag if they have one. Older saves without
an `Opening` tag keep an empty opening line. Drills and games from a set position
have no generated opening name.

The filter button in the top bar opens Lichess's filter sheet. Pick a side
(White or Black), any results (Wins, Losses, Draws) and any kinds of game
(Unfinished, Finished, Endgame drills, Imported), then Submit. Choices in one
group combine with "or" and groups combine with "and"; imported games have no
side or result of yours, so picking a side or result hides them. The badge
counts the groups in use, and Reset clears them. The filter lasts until you
leave Recent games.

Recent shows 20 games at first and loads 20 more as you near the end of the
list, as Lichess's game history does, so a large library opens quickly and
never has to fit in memory at once. With a filter, each new batch holds 20
matching games. Select all and Delete all cover every matching or saved game,
including those not loaded yet.

Launch opens Home and puts an interrupted ordinary game in Recent as Unfinished.
Opening it resumes the saved state; it does not deduct closed-app wall time.
See [Play and clocks](PLAY_AND_CLOCKS.md). Unreadable future-format items can be
skipped and preserved while other games remain usable; follow the displayed notice.

## Import games

Use **Recent games → ⋮ → Import PGN** to add every game in a file. The action is
available for an empty list too. Import checks every game before adding any,
skips duplicate games, and shows progress for longer operations. A game that
can't be read (another variant, an illegal move, too long) or is too large to
save is left out and counted in the summary, as Lichess's importer lists the
rest; a file with no usable game is rejected. Different
headers, comments, clocks or variations can make otherwise similar games distinct.
Import does not replace a running game.

Games and finished drills exported by Mobile Maia return with their Maia rating,
player side, result, date and drill marker. Other PGNs remain imported games.
An unfinished game restored from PGN continues untimed because PGN does not
contain its live clock checkpoint.

For analysis without adding games to Recent, use **Analysis → Open PGN file**
or paste through **Import PGN**. A multi-game document offers a searchable chooser;
selecting a game validates and opens it, and Back returns to the same chooser.
A single game opens directly. These analysis screens and their search state
remain in memory only.

Choose files through the app's own actions; incoming Android Open with/share
intents do not open PGNs in Mobile Maia. The shared document limit is **5 MiB**.
Binary or malformed input is rejected; common Unicode and Windows-1252 PGNs are
supported, and a trailing DOS end-of-file byte or a form feed is read as text. One bad selected analysis game does not prevent trying another.

## Export and analysis

Long-press a Recent item or choose **Select games**, then select games or use
**Select all**. **Export games** offers **Save PGN file** and **Share PGN** in
displayed order. A selection larger than 5 MiB splits into numbered files of at
most 5 MiB each. In the 2.9 Preview source, names include the export date,
such as `mobile-maia_2026-12-13_1-of-3.pgn`. Save asks where to put each
file and stops if you cancel; Share sends the files together. Import each file
to restore the whole selection. A large export shows its progress with
**Cancel**. If one game can't be exported, nothing is saved or shared and the
message names that game (players and date). Individual games over 450,000 UTF-8 bytes are
skipped when adding to Recent, so retain their exported PGNs for analysis.
Analysis/Review also offers **Copy PGN**.

**Include analysis** starts checked in the export menu. Unchecking it strips
computer evaluations and quality grades from the exported copy while retaining
comments, clocks, variations and other positional annotations. It does not erase
stored analysis. The choice lasts for that screen, not as a global preference.

PGN transfers chess content, not app preferences, sampling captures or live
clock/motor checkpoints. To move games between channels/installations, export
them, transfer the file, then import it in the receiving app.

Maia-specific choices: [saved content](LICHESS_DIFFERENCES.md#d15),
[Recent navigation](LICHESS_DIFFERENCES.md#d41), [import/export](LICHESS_DIFFERENCES.md#d44),
[paging](LICHESS_DIFFERENCES.md#d82),
[unreadable items](LICHESS_DIFFERENCES.md#d65) and [decoding](LICHESS_DIFFERENCES.md#d68).
Implementation: [Architecture](ARCHITECTURE.md#pgn-entry-and-resource-boundaries).

## Updating from 2.7

Export games you want to keep as PGN before updating. Existing files move
automatically into SQLite and are checked during the move. Older versions such
as 2.7.1 cannot read those database games after a downgrade. The migration
checks do not provide a backup against later database damage.
