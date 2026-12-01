package options;

class OptionsSearchSubState extends BaseOptionsMenu
{
	public function new(start:String)
	{
		title = 'Search';
		rpcTitle = 'Searching Settings';
		optionsArray = [];
		super();

		searchBar.text = start;
		searchBar.focus();
		search(start);
	}
}
