package funkin.modding.compat;

#if MOD_COMPAT
/**
 * The different types of cutscenes, determines how the game behaves when the video is finished.
 */
enum OldCutsceneType
{
  STARTING; // The default cutscene type. Starts the countdown after the video is done.
  MIDSONG; // Does nothing.
  ENDING; // Ends the song after the video is done.
}

class CutsceneType
{
  public static var STARTING(get, never):OldCutsceneType;

  public static function get_STARTING():OldCutsceneType
  {
    return OldCutsceneType.STARTING;
  }

  public static var MIDSONG(get, never):OldCutsceneType;

  public static function get_MIDSONG():OldCutsceneType
  {
    return OldCutsceneType.MIDSONG;
  }

  public static var ENDING(get, never):OldCutsceneType;

  public static function get_ENDING():OldCutsceneType
  {
    return OldCutsceneType.ENDING;
  }
}
#end
