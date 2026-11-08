package funkin.play.cutscene;

/**
 * The different types of cutscenes, determines how the game behaves when the cutscene is finished.
 */
enum CutsceneType
{
  STARTING; // The default cutscene type. Starts the countdown after the сutscene (or a cutscene queue) is done.
  MIDSONG; // Does nothing.
  ENDING; // Ends the song after the cutscene is done.
}
