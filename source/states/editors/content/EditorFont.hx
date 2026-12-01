package states.editors.content;

import flixel.FlxBasic;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;
import flixel.system.FlxAssets;

// swaps the default font while the chart editor is open
class EditorFont
{
	public static inline var DEFAULT:String = 'Default';

	static var oldFont:String = null;
	static var done:haxe.ds.ObjectMap<FlxText, Int> = new haxe.ds.ObjectMap();

	public static function list():Array<String>
	{
		var names:Array<String> = [DEFAULT, 'VCR', 'JetBrains Mono'];
		#if MODS_ALLOWED
		var folders:Array<String> = [Paths.mods('fonts/')];
		for (mod in Mods.getModDirectories()) folders.push(Paths.mods('$mod/fonts/'));

		var found:Array<String> = [];
		for (dir in folders)
		{
			if(!FileSystem.exists(dir) || !FileSystem.isDirectory(dir)) continue;
			for(f in FileSystem.readDirectory(dir))
			{
				var low:String = f.toLowerCase();
				if((low.endsWith('.ttf') || low.endsWith('.otf')) && low != 'vcr.ttf' && low != 'jetbrains.ttf' && !found.contains(f)) found.push(f);
			}
		}
		found.sort((a, b) -> a.toLowerCase() < b.toLowerCase() ? -1 : (a.toLowerCase() > b.toLowerCase() ? 1 : 0));
		for (f in found) names.push(f);
		#end
		return names;
	}

	public static function path():String
	{
		var pick:String = ClientPrefs.data.chartEditorFont;
		switch(pick)
		{
			case null | '' | 'Default': return null;
			case 'VCR': return Paths.font('vcr.ttf');
			case 'JetBrains Mono': return Paths.font('jetbrains.ttf');
		}

		#if MODS_ALLOWED
		var file:String = Paths.font(pick);
		if(FileSystem.exists(file)) return file;
		for(mod in Mods.getModDirectories())
		{
			var modFile:String = Paths.mods('$mod/fonts/$pick');
			if(FileSystem.exists(modFile)) return modFile;
		}
		#end
		return null;
	}

	public static function apply()
	{
		if(oldFont == null) oldFont = FlxAssets.FONT_DEFAULT;
		var file:String = path();
		FlxAssets.FONT_DEFAULT = file != null ? file : oldFont;
		done = new haxe.ds.ObjectMap();
		if(active() && !FlxG.signals.postUpdate.has(fitAll)) FlxG.signals.postUpdate.add(fitAll);
	}

	public static function restore()
	{
		if(oldFont != null) FlxAssets.FONT_DEFAULT = oldFont;
		FlxG.signals.postUpdate.remove(fitAll);
		done = new haxe.ds.ObjectMap();
	}

	public static inline function active():Bool
		return oldFont != null && FlxAssets.FONT_DEFAULT != oldFont;

	// real fonts at size 8 are unreadable, the pixel one was made for it
	static function fitAll()
	{
		var state:flixel.FlxState = FlxG.state;
		try {
			while(state != null)
			{
				fit(state, 0);
				state = state.subState;
			}
		} catch(e:Dynamic) {
			trace('editor font gave up: $e');
			FlxG.signals.postUpdate.remove(fitAll);
		}
	}

	static function fit(obj:FlxBasic, depth:Int)
	{
		if(obj == null || !obj.exists || depth > 12) return;
		if(obj is FlxText)
		{
			var txt:FlxText = cast obj;
			if(txt.size > 10 || done.get(txt) == txt.size) return;
			txt.size = Math.round(txt.size * 1.25);
			txt.antialiasing = true;
			done.set(txt, txt.size);
			return;
		}
		// caret math breaks if the text size changes under it
		if(obj is PsychUIInputText) return;

		var list:Array<Dynamic> = null;
		if(obj is FlxTypedSpriteGroup)
		{
			var inner = @:privateAccess (cast obj:FlxTypedSpriteGroup<FlxSprite>).group;
			if(inner != null) list = inner.members;
		}
		else if(obj is FlxTypedGroup) list = (cast obj:FlxTypedGroup<FlxBasic>).members;

		// dont walk the note groups lol
		if(list == null || list.length > 400) return;
		for(m in list) fit(m, depth + 1);
	}
}
