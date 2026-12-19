package funkin.util.macro;

#if macro
import haxe.macro.Context;
import haxe.macro.Expr;
import haxe.macro.Type;
#end

/**
 * Injects the manifest class that Polymod reads out of a compiled (cppia) script.
 */
class CppiaManifestMacro
{
  #if macro
  static final MANIFEST_NAME:String = 'PolymodCppiaManifest';

  /**
   * Call from a mod's build command as
   * `--macro funkin.util.macro.CppiaManifestMacro.build(['MyClass'])`.
   *
   * @param classNames The modules this cppia provides, as fully qualified names.
   */
  public static function build(classNames:Array<String>):Void
  {
    if (classNames == null || classNames.length == 0)
    {
      Context.error('CppiaManifestMacro.build() needs at least one class name.', Context.currentPos());
      return;
    }

    var version:String = Context.definedValue('funkin_script');
    if (version == null) version = Context.definedValue('funkin');
    if (version == null)
    {
      Context.error('CppiaManifestMacro.build() could not read the "funkin_script" define. Build against the game hxml.', Context.currentPos());
      return;
    }

    // Types are not guaranteed to be defined yet, so we defer the manifest creation until after all macros have run.
    Context.onAfterInitMacros(() -> defineManifest(classNames.filter(isClass), version));

    CppiaPruneMacro.register(classNames);
  }

  static function isClass(name:String):Bool
  {
    return switch (Context.follow(Context.getType(name)))
    {
      case TInst(_, _): true;
      default: false;
    }
  }

  static function defineManifest(classNames:Array<String>, version:String):Void
  {
    var pos = Context.currentPos();

    if (classNames.length == 0)
    {
      Context.error('CppiaManifestMacro.build() found no classes, only other types.', pos);
      return;
    }

    var classRefs:Array<Expr> = [for (className in classNames) macro $p{className.split('.')}];

    Context.defineType(
      {
        pack: [],
        name: MANIFEST_NAME,
        pos: pos,
        meta: [{name: ':keep', pos: pos}],
        kind: TDClass(),
        fields: [
          {
            name: 'gameVersion',
            access: [APublic, AStatic],
            kind: FVar(macro :String, macro $v{version}),
            pos: pos
          },
          {
            name: 'scriptStamp',
            access: [APublic, AStatic],
            kind: FVar(macro :String, macro $v{'polymod-cppia-stamp:' + version}),
            pos: pos
          },
          {
            name: 'classes',
            access: [APublic, AStatic],
            kind: FVar(macro :Array<String>, macro $v{classNames}),
            pos: pos
          },
          {
            name: 'classRefs',
            access: [APublic, AStatic],
            kind: FVar(macro :Array<Class<Dynamic>>, {expr: EArrayDecl(classRefs), pos: pos}),
            pos: pos
          }
        ]
      });
  }
  #end
}
