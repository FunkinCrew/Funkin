package funkin.util.file;

import haxe.io.Path;

/**
 * The game's own file types. Each is a ZIP archive under another extension.
 */
enum abstract FunkinFileType(String) to String
{
  /**
   * A song's charts, metadata and audio.
   */
  var CHART = 'fnfc';

  /**
   * A stage's data and textures.
   */
  var STAGE = 'fnfs';

  /**
   * A character's data and textures.
   */
  var CHARACTER = 'fnfchar';

  /**
   * A notestyle's data and textures.
   */
  var NOTESTYLE = 'fnfn';

  /**
   * A mod, installed into the mods folder.
   */
  var MOD = 'fnfmod';

  /**
   * Every file type, in the order they're listed.
   */
  public static final ALL:Array<FunkinFileType> = [CHART, STAGE, CHARACTER, NOTESTYLE, MOD];

  /**
   * The extension, without the dot.
   */
  public var extension(get, never):String;

  inline function get_extension():String
  {
    return this;
  }

  /**
   * The name shown in file dialogs.
   */
  public var description(get, never):String;

  function get_description():String
  {
    return switch (cast this : FunkinFileType)
    {
      case CHART: 'Friday Night Funkin\' Chart';
      case STAGE: 'Friday Night Funkin\' Stage';
      case CHARACTER: 'Friday Night Funkin\' Character';
      case NOTESTYLE: 'Friday Night Funkin\' Notestyle';
      case MOD: 'Friday Night Funkin\' Mod';
    };
  }

  /**
   * The program ID Windows associates the extension with, like `Funkin.Chart`.
   */
  public var programId(get, never):String;

  function get_programId():String
  {
    return switch (cast this : FunkinFileType)
    {
      case CHART: 'Funkin.Chart';
      case STAGE: 'Funkin.Stage';
      case CHARACTER: 'Funkin.Character';
      case NOTESTYLE: 'Funkin.Notestyle';
      case MOD: 'Funkin.Mod';
    };
  }

  /**
   * The MIME type Linux associates the extension with, like `application/x-funkin-chart`.
   */
  public var mimeType(get, never):String;

  function get_mimeType():String
  {
    return switch (cast this : FunkinFileType)
    {
      case CHART: 'application/x-funkin-chart';
      case STAGE: 'application/x-funkin-stage';
      case CHARACTER: 'application/x-funkin-character';
      case NOTESTYLE: 'application/x-funkin-notestyle';
      case MOD: 'application/x-funkin-mod';
    };
  }

  /**
   * The pattern file dialogs filter by, like `*.fnfc`.
   */
  public var pattern(get, never):String;

  inline function get_pattern():String
  {
    return '*.$this';
  }

  /**
   * Whether a path has this type's extension.
   */
  public function matches(path:String):Bool
  {
    return Path.extension(path).toLowerCase() == this;
  }

  /**
   * The file type of a path, from its extension, or `null` if it isn't one of the game's.
   */
  public static function fromPath(path:Null<String>):Null<FunkinFileType>
  {
    if (path == null) return null;
    var extension:String = Path.extension(path).toLowerCase();
    for (type in ALL)
    {
      if (type.extension == extension) return type;
    }
    return null;
  }
}
