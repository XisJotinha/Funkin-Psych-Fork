package psychlua;

import objects.Note;
import objects.Character;

class ScriptEvents {}

class CancellableEvent
{
	public var cancelled:Bool = false;
	public var data:Dynamic = {};

	@:allow(states.PlayState)
	var __continueCalls:Bool = true;

	public function new() {}

	public function preventDefault(c:Bool = true)
	{
		cancelled = true;
		__continueCalls = c;
	}

	public function cancel(c:Bool = true)
		preventDefault(c);

	public function toString():String
	{
		var name:String = Type.getClassName(Type.getClass(this)).split('.').pop();
		return '[$name${cancelled ? " (Cancelled)" : ""}]';
	}
}

// note is null when the hit came from the notefield, it doesnt make Note objects
class NoteHitEvent extends CancellableEvent
{
	public var note:Note;
	public var characters:Array<Character>;
	public var character(get, set):Character;
	public var player:Bool;
	public var noteType:String = '';
	public var direction:Int;
	public var isSustainNote:Bool = false;
	public var animSuffix:String = '';
	public var rating:String = 'sick';
	public var score:Int = 0;
	public var healthGain:Float = 0.023;
	public var showSplash:Bool = false;

	public var animCancelled:Bool = false;
	public var strumGlowCancelled:Bool = false;
	public var deleteNote:Bool = true;
	public var unmuteVocals:Bool = true;
	public var enableCamZooming:Bool = true;

	public function new(note:Note, direction:Int, player:Bool, characters:Array<Character>)
	{
		super();
		this.note = note;
		this.direction = direction;
		this.player = player;
		this.characters = characters;
		if(note == null) return;

		noteType = note.noteType;
		isSustainNote = note.isSustainNote;
		animSuffix = note.animSuffix;
		if(note.rating != 'unknown') rating = note.rating;
		healthGain = note.hitHealth;
		showSplash = !note.isSustainNote && note.noteSplashData != null && !note.noteSplashData.disabled;
	}

	public function preventAnim() animCancelled = true;
	public function cancelAnim() preventAnim();
	public function preventDeletion() deleteNote = false;
	public function cancelDeletion() preventDeletion();
	public function forceDeletion() deleteNote = true;
	public function preventStrumGlow() strumGlowCancelled = true;
	public function cancelStrumGlow() preventStrumGlow();
	public function preventVocalsUnmute() unmuteVocals = false;
	public function cancelVocalsUnmute() preventVocalsUnmute();
	public function preventCamZooming() enableCamZooming = false;
	public function cancelCamZooming() preventCamZooming();

	function get_character():Character
		return characters != null ? characters[0] : null;

	function set_character(char:Character):Character
	{
		characters = [char];
		return char;
	}
}

class NoteMissEvent extends CancellableEvent
{
	public var note:Note;
	public var characters:Array<Character>;
	public var character(get, set):Character;
	public var playerID:Int;
	public var noteType:String;
	public var direction:Int;
	public var ghostMiss:Bool;
	public var healthGain:Float;
	public var misses:Bool = true;

	public function new(note:Note, direction:Int, characters:Array<Character>, playerID:Int, ghost:Bool = false)
	{
		super();
		this.note = note;
		this.direction = direction;
		this.characters = characters;
		this.playerID = playerID;
		ghostMiss = ghost;
		noteType = note != null ? note.noteType : null;
		healthGain = note != null ? -note.missHealth : -0.1;
	}

	function get_character():Character
		return characters != null ? characters[0] : null;

	function set_character(char:Character):Character
	{
		characters = [char];
		return char;
	}
}

class EventGameEvent extends CancellableEvent
{
	public var event:{name:String, params:Array<Dynamic>, time:Float};

	public function new(name:String, value1:String, value2:String, time:Float)
	{
		super();
		event = {name: name, params: [value1, value2], time: time};
	}
}

class CountdownEvent extends CancellableEvent
{
	public var swagCounter:Int;

	public function new(swagCounter:Int)
	{
		super();
		this.swagCounter = swagCounter;
	}
}
