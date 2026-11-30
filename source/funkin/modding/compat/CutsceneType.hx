package funkin.modding.compat;

/**
 * The different types of cutscenes, determines how the game behaves when the video is finished.
 */
enum CutsceneType
{
  STARTING; // The default cutscene type. Starts the countdown after the video is done.
  MIDSONG; // Does nothing.
  ENDING; // Ends the song after the video is done.
}
