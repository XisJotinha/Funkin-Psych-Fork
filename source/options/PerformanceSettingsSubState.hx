package options;

class PerformanceSettingsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = Language.getPhrase('performance_menu', 'Performance Settings');
		rpcTitle = 'Performance Settings Menu';

		var option:Option = new Option('Characters & BG',
			'If unchecked, characters and the stage get hidden while playing.\nGood for spam charts, nobody is looking at bf anyway.',
			'charsAndBG',
			BOOL);
		addOption(option);

		var option:Option = new Option('Note Stack Merge',
			'Notes in the same lane closer than this on screen get drawn as one.\nHigher is faster on spam charts, 0 turns it off.',
			'noteStackMerge',
			FLOAT);
		option.displayFormat = '%vpx';
		option.scrollSpeed = 5;
		option.minValue = 0.0;
		option.maxValue = 10.0;
		option.changeValue = 0.01;
		option.decimals = 2;
		addOption(option);

		var option:Option = new Option('Note Draw Skip',
			'Notes closer than this on screen get skipped when drawing.\nHigher is faster, 0 draws everything.',
			'noteDrawSkip',
			FLOAT);
		option.displayFormat = '%vpx';
		option.scrollSpeed = 2;
		option.minValue = 0.0;
		option.maxValue = 4.0;
		option.changeValue = 0.25;
		option.decimals = 2;
		addOption(option);

		var option:Option = new Option('Note Streaming',
			"Loads notes in the background while playing instead of all at once.\nAuto only streams big charts (around 500k+ notes).",
			'noteStreamMode',
			STRING,
			['Auto', 'On', 'Off']);
		addOption(option);

		var option:Option = new Option('Stream Ahead',
			'How far ahead streaming keeps notes loaded.\nHigher uses more memory.',
			'noteStreamAhead',
			INT);
		option.displayFormat = '%vs';
		option.scrollSpeed = 10;
		option.minValue = 3;
		option.maxValue = 30;
		addOption(option);

		var option:Option = new Option('Chart Load Threads',
			'Threads used to build the note cache.\n0 picks it from your CPU.',
			'noteLoadThreads',
			INT);
		option.scrollSpeed = 8;
		option.minValue = 0;
		option.maxValue = 16;
		addOption(option);

		var option:Option = new Option('Show Note Stats',
			'Shows rendered / skipped notes, memory and stream state.',
			'showNoteStats',
			BOOL);
		addOption(option);

		super();
	}
}
