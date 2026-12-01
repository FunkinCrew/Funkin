package funkin.play.cutscene.type;

/**
 * A enum that defines the type of the cutscene.
 */
enum CutsceneType
{
  /**
   * Basically the default type, because the cutscene class is supposed to be a base for custom cutscenes.
   */
  CUSTOM;

  /**
   * The cutscene is a video cutscene.
   */
  VIDEO;

  /**
   * The cutscene is a conversation.
   */
  CONVERSATION;
}
