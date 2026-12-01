package aqua;

import flixel.FlxState;
import flixel.FlxG;

class FLACTestShit extends FlxState
{
	override public function create():Void
	{
        super.create();
        FlxG.sound.playMusic(Paths.music('test/SacredBeast'));
	}
}
