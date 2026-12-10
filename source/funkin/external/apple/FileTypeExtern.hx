package funkin.external.apple;

#if (macos && cpp)
/**
 * A Haxe extern for the Apple File Type API, which allows the game to register itself as a handler for its own file types.
 */
@:build(funkin.util.macro.LinkerMacro.xml('project/Build.xml'))
@:include('FileTypeExtern.hpp')
@:unreflective
extern class FileTypeExtern
{
  /**
   * Makes this application bundle the default handler for one of its exported document types.
   * @param typeSuffix The last part of the type's identifier, after the bundle identifier, like `fnfc`.
   * @return Whether this bundle handles the type once the call returns.
   */
  @:native('Apple_FileType_Register')
  static function register(typeSuffix:cpp.ConstCharStar):Bool;

  /**
   * Checks whether this application bundle is already the default handler for one of its document types.
   * @param typeSuffix The last part of the type's identifier, after the bundle identifier, like `fnfc`.
   * @return Whether this bundle currently handles the type.
   */
  @:native('Apple_FileType_IsRegistered')
  static function isRegistered(typeSuffix:cpp.ConstCharStar):Bool;

  /**
   * Calls the given callback whenever a file of one of the game's own types is opened by the operating system.
   * @param callback The function to invoke for each opened file.
   */
  @:native('Apple_FileType_SetCallback')
  static function setCallback(callback:cpp.Callable<(path:cpp.ConstCharStar) -> Void>):Void;
}
#end
