// The AI RPG launcher: a small Windows program beside the game (AI RPG.exe at
// the install's root), built by tools/release/build_release.py with the C#
// compiler every Windows has (.NET Framework 4.8, C# 5).
//
// It's also how new players install the game: run from anywhere (the release's
// AI-RPG-Launcher.exe, from Downloads), with no install beside it and none
// recorded, it asks where to put the game (InstallFolder; %LOCALAPPDATA%\Programs\AI RPG
// by default), copies itself there as AI RPG.exe, can add desktop and Start
// menu shortcuts, and downloads the game into it. Where the install is, is kept
// in %LOCALAPPDATA%\AI RPG\install.txt, so a copy elsewhere finds it; a launcher
// inside an install uses its own folder. Profile Options' Move... moves the
// whole install (every profile's files; saves stay in the user folder).
//
// The install:
//   AI RPG.exe          this launcher
//   engine/             the Godot engine and the boot pack of the version played
//   versions/<x.y.z>/   each version's packs, its boot.pck and manifest.json
//   profiles.json       the launcher profiles (name, version, updates, mods on)
//   mods/               every mod (.pck / .zip); each profile turns on its own
//   launcher.cfg        the version picked (the engine's own fallback)
//
// Each profile plays a version of its own, with its own characters, options
// and bots (the game's --launcher-profile), and the mods it has turned on. The
// launcher shows the patch notes and the profiles (New Profile with any
// version installed or on the server; Profile Options to rename, move to a
// newer or other version, follow updates, open its saves, delete; Mods to
// turn mods on or off for it). It fetches the newest release
// for the profiles that follow updates as soon as it's found (each pack copied
// from an installed version holding the same one, else downloaded, and checked
// against its manifest's sha256), the engine when a version needs another, and
// itself when the release has a new launcher; versions no profile plays are
// removed, the newest kept. Play puts the version's boot pack beside the engine
// and starts it with `-- --launched --version= --launcher-profile=`.
//
// Tests: AI_RPG_PACK_SOURCE=<folders> reads releases (manifest.json, packs, the
// zips, the launcher) from folders, ';' between them, in place of GitHub;
// `--auto-play` plays once the update check is done; `--open=new|options|mods` opens
// a sheet; `--shot=<png>` saves the window then; `--install=<folder>` installs
// there without asking, `--move-to=<folder>` moves the install there;
// AI_RPG_LAUNCHER_TEST_HOME=<folder> keeps the install record and shortcuts in
// that folder; arguments after `--` go on to the game.

using System;
using System.Collections;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Text;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Net;
using System.Net.Http;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Threading.Tasks;
using System.Web.Script.Serialization;
using System.Windows.Forms;

static class Program
{
	[STAThread]
	static void Main(string[] args)
	{
		ServicePointManager.SecurityProtocol = SecurityProtocolType.Tls12;
		// Anything that goes wrong is written beside the launcher.
		var log = Path.Combine(Path.GetDirectoryName(Application.ExecutablePath), "launcher_error.txt");
		Application.SetUnhandledExceptionMode(UnhandledExceptionMode.CatchException);
		Application.ThreadException += (s, e) => { File.WriteAllText(log, e.Exception.ToString()); MessageBox.Show(e.Exception.Message, "AI RPG"); };
		AppDomain.CurrentDomain.UnhandledException += (s, e) => File.WriteAllText(log, e.ExceptionObject.ToString());
		Application.EnableVisualStyles();
		Application.SetCompatibleTextRenderingDefault(false);
		Application.Run(new LauncherForm(args));
	}
}

// Colours and fonts: the game's Gothic gilt (ui/ui_style.gd), Cinzel for titles.
static class Theme
{
	public static readonly Color Back = Color.FromArgb(23, 21, 26);
	public static readonly Color Band = Color.FromArgb(33, 29, 34);
	public static readonly Color Slot = Color.FromArgb(13, 11, 14);
	public static readonly Color Gold = ColorTranslator.FromHtml("#a8843a");
	public static readonly Color GoldDark = ColorTranslator.FromHtml("#6a5326");
	public static readonly Color GoldBright = ColorTranslator.FromHtml("#e6c876");
	public static readonly Color Text = ColorTranslator.FromHtml("#cfc6b4");
	public static readonly Color Dim = ColorTranslator.FromHtml("#7d7462");
	public static readonly Color Button = ColorTranslator.FromHtml("#2a2116");
	public static readonly Color ButtonHover = ColorTranslator.FromHtml("#3a2d1a");
	public static readonly Color ButtonPressed = ColorTranslator.FromHtml("#17110a");
	static PrivateFontCollection fonts;

	// Windows' own text drawing (labels, TextRenderer) sees a font loaded from
	// memory only once it's registered with it too.
	[DllImport("gdi32.dll")] static extern IntPtr AddFontMemResourceEx(IntPtr font, uint length, IntPtr reserved, ref uint fonts);

	public static Font Title(float size)
	{
		if (fonts == null)
		{
			fonts = new PrivateFontCollection();
			using (var stream = typeof(Theme).Assembly.GetManifestResourceStream("Cinzel.ttf"))
			{
				if (stream != null)
				{
					var data = new byte[stream.Length];
					stream.Read(data, 0, data.Length);
					var memory = Marshal.AllocCoTaskMem(data.Length);
					Marshal.Copy(data, 0, memory, data.Length);
					fonts.AddMemoryFont(memory, data.Length);
					uint count = 0;
					AddFontMemResourceEx(memory, (uint)data.Length, IntPtr.Zero, ref count);
				}
			}
		}
		return fonts.Families.Length > 0 ? new Font(fonts.Families[0], size, FontStyle.Regular, GraphicsUnit.Pixel)
			: new Font("Georgia", size, FontStyle.Regular, GraphicsUnit.Pixel);
	}

	public static Font Body(float size, bool bold = false)
	{
		return new Font("Segoe UI", size, bold ? FontStyle.Bold : FontStyle.Regular, GraphicsUnit.Pixel);
	}
}

// A button drawn in the gilt look: dark fill, gold edge, brighter on hover.
class GiltButton : Control
{
	bool hover, down;
	public Color Fill = Theme.Button, HoverFill = Theme.ButtonHover, Edge = Theme.Gold, TextColor = Theme.Text, HoverText = Color.FromArgb(255, 240, 192);
	public bool Flat;

	public GiltButton(string text, Font font)
	{
		Text = text;
		Font = font;
		Cursor = Cursors.Hand;
		SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
	}

	protected override void OnMouseEnter(EventArgs e) { hover = true; Invalidate(); base.OnMouseEnter(e); }
	protected override void OnMouseLeave(EventArgs e) { hover = false; down = false; Invalidate(); base.OnMouseLeave(e); }
	protected override void OnMouseDown(MouseEventArgs e) { down = true; Invalidate(); base.OnMouseDown(e); }
	protected override void OnMouseUp(MouseEventArgs e) { down = false; Invalidate(); base.OnMouseUp(e); }
	protected override void OnEnabledChanged(EventArgs e) { Invalidate(); base.OnEnabledChanged(e); }

	protected override void OnPaint(PaintEventArgs e)
	{
		var g = e.Graphics;
		g.SmoothingMode = SmoothingMode.AntiAlias;
		g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
		var fill = !Enabled ? Color.FromArgb(31, 28, 28) : down ? Theme.ButtonPressed : hover ? HoverFill : Fill;
		g.Clear(Parent != null ? Parent.BackColor : Theme.Back);
		var box = new Rectangle(0, 0, Width - 1, Height - 1);
		using (var brush = new SolidBrush(fill))
			g.FillRectangle(brush, box);
		if (!Flat)
			using (var pen = new Pen(!Enabled ? Color.FromArgb(77, 71, 61) : hover ? Theme.GoldBright : Edge))
				g.DrawRectangle(pen, box);
		var color = !Enabled ? Theme.Dim : hover ? HoverText : TextColor;
		TextRenderer.DrawText(g, Text, Font, new Rectangle(0, 0, Width, Height), color,
			TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine);
	}
}

// A tick box in the gilt look.
class GiltCheck : Control
{
	bool hover;
	public bool Checked;
	// A second line under the text (a mod's details), and whether it warns.
	public string Note = "";
	public bool NoteWarns;
	public event EventHandler Toggled;

	public GiltCheck(string text, Font font)
	{
		Text = text;
		Font = font;
		Cursor = Cursors.Hand;
		SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint | ControlStyles.OptimizedDoubleBuffer, true);
	}

	protected override void OnMouseEnter(EventArgs e) { hover = true; Invalidate(); }
	protected override void OnMouseLeave(EventArgs e) { hover = false; Invalidate(); }

	protected override void OnClick(EventArgs e)
	{
		Checked = !Checked;
		Invalidate();
		if (Toggled != null) Toggled(this, e);
	}

	protected override void OnPaint(PaintEventArgs e)
	{
		var g = e.Graphics;
		g.Clear(Parent.BackColor);
		var size = Math.Min(Height - 8, 20);
		var box = new Rectangle(1, (Height - size) / 2, size, size);
		using (var brush = new SolidBrush(Theme.Slot))
			g.FillRectangle(brush, box);
		using (var pen = new Pen(hover ? Theme.GoldBright : Theme.Gold))
			g.DrawRectangle(pen, box);
		if (Checked)
			using (var brush = new SolidBrush(Theme.GoldBright))
				g.FillRectangle(brush, Rectangle.Inflate(box, -4, -4));
		if (Note == "")
		{
			TextRenderer.DrawText(g, Text, Font, new Point(box.Right + 8, (Height - Font.Height) / 2), Theme.Text);
			return;
		}
		TextRenderer.DrawText(g, Text, Font, new Point(box.Right + 8, Height / 2 - Font.Height), Theme.Text);
		using (var small = Theme.Body(12))
			TextRenderer.DrawText(g, Note, small, new Point(box.Right + 8, Height / 2 + 1), NoteWarns ? Color.FromArgb(230, 130, 100) : Theme.GoldDark);
	}
}

// The progress bar: a gold fill in a dark trough.
class GiltBar : Control
{
	double value;
	public double Value { get { return value; } set { this.value = Math.Max(0, Math.Min(1, value)); Invalidate(); } }

	public GiltBar() { SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint | ControlStyles.OptimizedDoubleBuffer, true); }

	protected override void OnPaint(PaintEventArgs e)
	{
		var g = e.Graphics;
		var box = new Rectangle(0, 0, Width - 1, Height - 1);
		using (var brush = new SolidBrush(Theme.Slot))
			g.FillRectangle(brush, box);
		using (var brush = new SolidBrush(Theme.Gold))
			g.FillRectangle(brush, new Rectangle(2, 2, (int)((Width - 4) * value), Height - 4));
		using (var pen = new Pen(Theme.GoldDark))
			g.DrawRectangle(pen, box);
	}
}

// The menus' look (the version picker).
class GiltMenuColours : ProfessionalColorTable
{
	public override Color ToolStripDropDownBackground { get { return Theme.Slot; } }
	public override Color MenuBorder { get { return Theme.Gold; } }
	public override Color MenuItemBorder { get { return Theme.GoldDark; } }
	public override Color MenuItemSelected { get { return Theme.ButtonHover; } }
	public override Color ImageMarginGradientBegin { get { return Theme.Slot; } }
	public override Color ImageMarginGradientMiddle { get { return Theme.Slot; } }
	public override Color ImageMarginGradientEnd { get { return Theme.Slot; } }
}

// A launcher profile: a name, the version it plays, whether it moves to new
// versions by itself, and the mods it has on (file names in mods/). Its
// characters, options and bots are the game's profiles/<id>/ (the main
// profile's the usual folder).
class Profile
{
	public string Id = "", Name = "", Version = "";
	public bool AutoUpdate;
	public List<string> Mods = new List<string>();
}

class LauncherForm : Form
{
	const string Repo = "BountieHuntre/ai-rpg";
	const string ReleasesUrl = "https://api.github.com/repos/" + Repo + "/releases?per_page=30";
	const string AssetUrl = "https://github.com/" + Repo + "/releases/download/v{0}/{1}";
	const string SourceEnv = "AI_RPG_PACK_SOURCE";
	const string LauncherAsset = "AI-RPG-Launcher.exe";
	const string MainId = "main";
	const int TitleHeight = 34;

	// The install's folder; null until the player picks one on the first run.
	string root;
	readonly string[] args;
	readonly JavaScriptSerializer json = new JavaScriptSerializer { MaxJsonLength = int.MaxValue };
	readonly HttpClient http = new HttpClient();
	// Installed versions: version -> manifest.
	readonly Dictionary<string, Dictionary<string, object>> installed = new Dictionary<string, Dictionary<string, object>>();
	// Versions on the server (or in the test sources): version -> where its
	// manifest is (a URL, or a folder).
	readonly Dictionary<string, string> available = new Dictionary<string, string>();
	readonly List<Profile> profiles = new List<Profile>();
	Profile current;
	Dictionary<string, object> latest;
	// Set once this launcher has handed over to a newer one: it does nothing more.
	bool replaced;
	bool busy;
	RichTextBox notes;
	GiltButton profileButton, options, modsButton, play, verify, checkUpdates;
	// While looking for releases (at start or from Check for Updates).
	bool checking;
	GiltBar bar;
	Label status;
	ContextMenuStrip profileMenu;
	Panel sheet;

	[DllImport("user32.dll")] static extern bool ReleaseCapture();
	[DllImport("uxtheme.dll", CharSet = CharSet.Unicode)] static extern int SetWindowTheme(IntPtr window, string app, string list);
	[DllImport("user32.dll")] static extern IntPtr SendMessage(IntPtr window, int message, int wParam, int lParam);

	public LauncherForm(string[] args)
	{
		this.args = args;
		http.DefaultRequestHeaders.UserAgent.ParseAdd("AI-RPG-Launcher");
		http.Timeout = TimeSpan.FromMinutes(30);
		Text = "AI RPG";
		FormBorderStyle = FormBorderStyle.None;
		StartPosition = FormStartPosition.CenterScreen;
		ClientSize = new Size(960, 600);
		BackColor = Theme.Back;
		DoubleBuffered = true;
		KeyPreview = true;
		try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch { }
		Build();
		root = InstallFolder.Find(args);
		var asked = args.FirstOrDefault(a => a.StartsWith("--install="));
		if (root == null && asked != null) SetUpInstall(asked.Substring(10), false);
		if (root != null) Begin();
		// Unseen until it has drawn itself once, so it never shows half drawn.
		Opacity = 0;
		Shown += async (sender, e) =>
		{
			Refresh();
			Opacity = 1;
			Activate();
			if (root == null) OpenInstall();
			else await Start();
		};
	}

	void Begin()
	{
		Tidy();
		Scan();
		ReadProfiles();
		Refresh_();
		ShowNewestNotes();
	}

	// A borderless window that still minimizes from the taskbar and casts a shadow.
	protected override CreateParams CreateParams
	{
		get
		{
			var p = base.CreateParams;
			p.Style |= 0x00020000; // WS_MINIMIZEBOX
			p.ClassStyle |= 0x00020000; // CS_DROPSHADOW
			return p;
		}
	}

	protected override void OnPaint(PaintEventArgs e)
	{
		base.OnPaint(e);
		using (var pen = new Pen(Theme.Gold, 2))
			e.Graphics.DrawRectangle(pen, 1, 1, Width - 2, Height - 2);
	}

	protected override void OnKeyDown(KeyEventArgs e)
	{
		if (e.KeyCode == Keys.Escape && sheet != null && root != null) CloseSheet();
		base.OnKeyDown(e);
	}

	// The window.

	void Build()
	{
		var title = new Panel { Bounds = new Rectangle(2, 2, Width - 4, TitleHeight), BackColor = Theme.Band };
		title.MouseDown += Drag;
		Controls.Add(title);
		var name = new Label { Text = "AI RPG", Font = Theme.Title(14), ForeColor = Theme.Dim, AutoSize = true, Location = new Point(12, 9) };
		name.MouseDown += Drag;
		title.Controls.Add(name);
		var close = WindowButton("✕", title.Width - 50, true);
		close.Click += (s, e) => Close();
		title.Controls.Add(close);
		var minimize = WindowButton("–", title.Width - 100, false);
		minimize.Click += (s, e) => WindowState = FormWindowState.Minimized;
		title.Controls.Add(minimize);

		Controls.Add(new Label { Text = "AI RPG", Font = Theme.Title(44), ForeColor = Theme.GoldBright, AutoSize = true, Location = new Point(22, 50), BackColor = Theme.Back });
		Controls.Add(Heading("PATCH NOTES", 26, 112));
		var frame = new Panel { Bounds = new Rectangle(24, 140, 592, 432), BackColor = Theme.GoldDark, Padding = new Padding(1) };
		var inner = new Panel { Dock = DockStyle.Fill, BackColor = Theme.Slot, Padding = new Padding(10, 8, 4, 8) };
		notes = new RichTextBox { Dock = DockStyle.Fill, ReadOnly = true, BorderStyle = BorderStyle.None, BackColor = Theme.Slot, ForeColor = Theme.Text, Font = Theme.Body(15), ScrollBars = RichTextBoxScrollBars.Vertical, DetectUrls = false, TabStop = false };
		inner.Controls.Add(notes);
		// Windows' dark scroll bar for the notes.
		notes.HandleCreated += (s, e) => SetWindowTheme(notes.Handle, "DarkMode_Explorer", null);
		frame.Controls.Add(inner);
		Controls.Add(frame);

		const int x = 640, w = 296;
		Controls.Add(Heading("PROFILE", x, 52));
		profileButton = new GiltButton("", Theme.Body(15, true)) { Bounds = new Rectangle(x, 80, w, 34), TextColor = Theme.GoldBright };
		profileMenu = DropMenu();
		Dropdown(profileButton, profileMenu, FillProfileMenu);
		Controls.Add(profileButton);
		options = new GiltButton("Profile Options", Theme.Body(15)) { Bounds = new Rectangle(x, 124, w, 38) };
		options.Click += (s, e) => OpenOptions();
		Controls.Add(options);
		modsButton = new GiltButton("Mods", Theme.Body(15)) { Bounds = new Rectangle(x, 172, w, 38) };
		modsButton.Click += (s, e) => OpenMods();
		Controls.Add(modsButton);
		verify = new GiltButton("Verify Files", Theme.Body(15)) { Bounds = new Rectangle(x, 220, w, 38) };
		verify.Click += async (s, e) => await VerifyFiles();
		Controls.Add(verify);
		checkUpdates = new GiltButton("Check for Updates", Theme.Body(15)) { Bounds = new Rectangle(x, 268, w, 38) };
		checkUpdates.Click += async (s, e) => await CheckLatest();
		Controls.Add(checkUpdates);
		status = new Label { Bounds = new Rectangle(x, 430, w, 60), Font = Theme.Body(14), ForeColor = Theme.Text, BackColor = Theme.Back, TextAlign = ContentAlignment.BottomLeft };
		Controls.Add(status);
		bar = new GiltBar { Bounds = new Rectangle(x, 494, w, 16) };
		Controls.Add(bar);
		play = new GiltButton("PLAY", Theme.Title(30)) { Bounds = new Rectangle(x, 518, w, 56), TextColor = Theme.GoldBright };
		play.Click += async (s, e) => await Play();
		Controls.Add(play);
	}

	static Label Heading(string text, int x, int y)
	{
		return new Label { Text = text, Font = Theme.Title(17), ForeColor = Theme.Gold, AutoSize = true, Location = new Point(x, y), BackColor = Color.Transparent };
	}

	// A list that drops from a button, as wide as it; clicking the button while
	// it's open closes it (the click that closes it doesn't open it again).
	static void Dropdown(GiltButton button, ContextMenuStrip menu, Action fill)
	{
		// When the list closed under the button: that press's click is the closing one.
		var closedOnButton = 0;
		menu.Closed += (s, e) =>
		{
			if (e.CloseReason == ToolStripDropDownCloseReason.AppClicked && button.ClientRectangle.Contains(button.PointToClient(Cursor.Position)))
				closedOnButton = Environment.TickCount;
		};
		button.Click += (s, e) =>
		{
			if (closedOnButton != 0 && Environment.TickCount - closedOnButton < 300) { closedOnButton = 0; return; }
			fill();
			foreach (ToolStripItem item in menu.Items)
			{
				item.AutoSize = false;
				item.Width = button.Width - 2;
				if (!(item is ToolStripSeparator)) item.Height = 28;
			}
			menu.MinimumSize = new Size(button.Width, 0);
			menu.MaximumSize = new Size(button.Width, 0);
			menu.Show(button, new Point(0, button.Height));
		};
	}

	static ContextMenuStrip DropMenu()
	{
		return new ContextMenuStrip { Renderer = new ToolStripProfessionalRenderer(new GiltMenuColours()), ShowImageMargin = false, Font = Theme.Body(15), ForeColor = Theme.Text, BackColor = Theme.Slot };
	}

	GiltButton WindowButton(string text, int x, bool closing)
	{
		var button = new GiltButton(text, Theme.Body(closing ? 15 : 18)) { Bounds = new Rectangle(x, 0, 48, TitleHeight), Flat = true, Fill = Theme.Band, TextColor = Theme.Gold };
		if (closing) { button.HoverFill = Color.FromArgb(178, 46, 36); button.HoverText = Color.White; }
		else button.HoverFill = Theme.ButtonHover;
		button.TabStop = false;
		return button;
	}

	// The title strip moves the window, as a system title bar would.
	void Drag(object sender, MouseEventArgs e)
	{
		if (e.Button != MouseButtons.Left) return;
		ReleaseCapture();
		SendMessage(Handle, 0xA1, 2, 0); // WM_NCLBUTTONDOWN, HTCAPTION
	}

	void SetStatus(string text, double progress = -1)
	{
		status.Text = text;
		if (progress >= 0) bar.Value = progress;
	}

	void Refresh_()
	{
		var ready = current != null && installed.ContainsKey(current.Version);
		play.Enabled = !busy && current != null && (ready || available.ContainsKey(current.Version));
		verify.Enabled = !busy && ready;
		checkUpdates.Enabled = !busy && !checking;
		options.Enabled = !busy && current != null;
		modsButton.Enabled = current != null;
		modsButton.Text = current == null || current.Mods.Count == 0 ? "Mods" : "Mods   (" + current.Mods.Count + " on)";
		profileButton.Enabled = !busy;
		profileButton.Text = current == null ? "No profile" : current.Name + "   ·   " + (current.Version != "" ? current.Version : "…") + "   ▾";
	}

	// The newest patch notes there are (installed or on the server).
	void ShowNewestNotes()
	{
		var newest = Newest();
		var have = newest != "" ? installed[newest] : null;
		ShowNotes(latest != null && (have == null || Compare(Str(latest, "version"), newest) > 0) ? latest : have);
	}

	void ShowNotes(Dictionary<string, object> manifest)
	{
		notes.Clear();
		var entries = manifest != null && manifest.ContainsKey("notes") ? manifest["notes"] as ArrayList : null;
		if (entries == null || entries.Count == 0)
		{
			Append("No patch notes.", Theme.Dim, Theme.Body(15));
			return;
		}
		foreach (Dictionary<string, object> entry in entries)
		{
			Append(Str(entry, "version"), Theme.GoldBright, Theme.Body(16, true));
			Append("   " + Str(entry, "date") + "\n", Theme.Dim, Theme.Body(14));
			var lines = entry.ContainsKey("notes") ? entry["notes"] as ArrayList : null;
			if (lines != null)
				foreach (var line in lines)
					Append("•  " + line + "\n", Theme.Text, Theme.Body(15));
			Append("\n", Theme.Text, Theme.Body(8));
		}
		notes.SelectionStart = 0;
		notes.ScrollToCaret();
	}

	void Append(string text, Color color, Font font)
	{
		notes.SelectionStart = notes.TextLength;
		notes.SelectionLength = 0;
		notes.SelectionColor = color;
		notes.SelectionFont = font;
		notes.AppendText(text);
	}

	// Profiles.

	string ProfilesPath { get { return Path.Combine(root, "profiles.json"); } }
	string ConfigPath { get { return Path.Combine(root, "launcher.cfg"); } }
	string VersionsDir { get { return Path.Combine(root, "versions"); } }
	string EngineDir { get { return Path.Combine(root, "engine"); } }

	string ModsDir { get { return Path.Combine(root, "mods"); } }

	// The mods in mods/, by name (the order they load in; the game puts a
	// content mod's requirements first): .pck and .zip files, and folders
	// holding a mod.json (content mods, docs/MODDING.md).
	List<string> ModFiles()
	{
		if (!Directory.Exists(ModsDir)) return new List<string>();
		var files = Directory.GetFiles(ModsDir).Select(Path.GetFileName)
			.Where(f => f.EndsWith(".pck", StringComparison.OrdinalIgnoreCase) || f.EndsWith(".zip", StringComparison.OrdinalIgnoreCase)).ToList();
		files.AddRange(Directory.GetDirectories(ModsDir).Where(d => File.Exists(Path.Combine(d, "mod.json"))).Select(Path.GetFileName));
		files.Sort(StringComparer.Ordinal);
		return files;
	}

	// A content mod's mod.json (in its folder, or at the top of its zip or in
	// one folder there), or null for packs and unreadable ones.
	Dictionary<string, object> ModInfo(string file)
	{
		try
		{
			var path = Path.Combine(ModsDir, file);
			string text = null;
			if (Directory.Exists(path))
				text = File.ReadAllText(Path.Combine(path, "mod.json"));
			else if (file.EndsWith(".zip", StringComparison.OrdinalIgnoreCase))
				using (var zip = ZipFile.OpenRead(path))
				{
					var entry = zip.Entries.Where(e => e.Name == "mod.json" && e.FullName.Count(c => c == '/') <= 1)
						.OrderBy(e => e.FullName.Length).FirstOrDefault();
					if (entry != null)
						using (var reader = new StreamReader(entry.Open()))
							text = reader.ReadToEnd();
				}
			return text == null ? null : json.DeserializeObject(text) as Dictionary<string, object>;
		}
		catch { return null; }
	}

	static string Field(Dictionary<string, object> info, string key)
	{
		object value;
		return info != null && info.TryGetValue(key, out value) && value != null ? value.ToString() : "";
	}

	// Where the game keeps the profile's characters, options and bots
	// (GameState's profile folder, with --launcher-profile): profiles/<id>/.
	// The saves from before profiles move into Main's the first time it's
	// asked for, as the game moves them (GameState._move_profile).
	string SavesDir(Profile profile)
	{
		var user = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Godot", "app_userdata", "AI RPG");
		var folder = Path.Combine(user, "profiles", profile.Id);
		if (profile.Id == MainId && !Directory.Exists(folder))
		{
			try
			{
				Directory.CreateDirectory(folder);
				foreach (var file in new[] { "settings.cfg", "options.cfg", "playerbots.json", "character.json" })
					if (File.Exists(Path.Combine(user, file))) File.Move(Path.Combine(user, file), Path.Combine(folder, file));
				if (Directory.Exists(Path.Combine(user, "characters"))) Directory.Move(Path.Combine(user, "characters"), Path.Combine(folder, "characters"));
			}
			catch { }
		}
		return folder;
	}

	// profiles.json; the first time, one Main profile from launcher.cfg (the
	// version and mods picked before profiles), on the newest version and
	// following updates, with the saves from before profiles.
	void ReadProfiles()
	{
		profiles.Clear();
		string selected = "";
		try
		{
			if (File.Exists(ProfilesPath))
			{
				var data = json.Deserialize<Dictionary<string, object>>(File.ReadAllText(ProfilesPath));
				selected = Str(data, "selected");
				foreach (Dictionary<string, object> entry in (ArrayList)data["profiles"])
				{
					var profile = new Profile { Id = Str(entry, "id"), Name = Str(entry, "name"), Version = Str(entry, "version"), AutoUpdate = Str(entry, "auto_update") == "True" };
					var on = entry.ContainsKey("mods") ? entry["mods"] as ArrayList : null;
					if (on != null) profile.Mods = on.Cast<object>().Select(m => m.ToString()).ToList();
					profiles.Add(profile);
				}
			}
		}
		catch { profiles.Clear(); }
		if (profiles.Count == 0)
		{
			// The mods there were all loaded before profiles, unless turned off.
			var main = new Profile { Id = MainId, Name = "Main", AutoUpdate = true, Version = Newest() };
			var modsOn = !File.Exists(ConfigPath) || !File.ReadAllLines(ConfigPath).Any(l => l.StartsWith("mods=") && l.Contains("false"));
			// Content mods came after profiles: only packs.
			if (modsOn) main.Mods = ModFiles().Where(f => ModInfo(f) == null).ToList();
			profiles.Add(main);
		}
		current = profiles.FirstOrDefault(p => p.Id == selected) ?? profiles[0];
		SaveProfiles();
	}

	// profiles.json, and launcher.cfg's version (what the engine plays when
	// started without the launcher).
	void SaveProfiles()
	{
		try
		{
			var list = profiles.Select(p => new Dictionary<string, object> {
				{ "id", p.Id }, { "name", p.Name }, { "version", p.Version }, { "auto_update", p.AutoUpdate }, { "mods", p.Mods.ToArray() } }).ToList();
			File.WriteAllText(ProfilesPath, json.Serialize(new Dictionary<string, object> { { "selected", current != null ? current.Id : "" }, { "profiles", list } }));
			File.WriteAllText(ConfigPath, "[launcher]\n\nversion=\"" + (current != null ? current.Version : "") + "\"\n");
		}
		catch { }
	}

	void FillProfileMenu()
	{
		profileMenu.Items.Clear();
		foreach (var profile in profiles)
		{
			var chosen = profile;
			var item = new ToolStripMenuItem(profile.Name + "    " + (profile.Version != "" ? profile.Version : "…")) { ForeColor = profile == current ? Theme.GoldBright : Theme.Text };
			item.Click += (s, e) => { current = chosen; SaveProfiles(); Refresh_(); NoteUpdates(); };
			profileMenu.Items.Add(item);
		}
		profileMenu.Items.Add(new ToolStripSeparator());
		var add = new ToolStripMenuItem("New Profile…") { ForeColor = Theme.Gold };
		add.Click += (s, e) => OpenNewProfile();
		profileMenu.Items.Add(add);
	}

	// A new profile's id: its name in lower case letters and digits, made unique.
	string NewId(string name)
	{
		var stem = new string(name.ToLowerInvariant().Where(c => char.IsLetterOrDigit(c)).ToArray());
		if (stem == "" || stem == MainId) stem = "profile";
		var id = stem;
		for (var n = 2; profiles.Any(p => p.Id == id); n++) id = stem + n;
		return id;
	}

	// Every version a profile can be set to, newest first: those installed and
	// those on the server.
	List<string> AllVersions()
	{
		return Ordered(installed.Keys.Concat(available.Keys).Distinct());
	}

	string VersionLabel(string version)
	{
		var newest = AllVersions().FirstOrDefault();
		return version + (version == newest ? "   (newest)" : "") + (installed.ContainsKey(version) ? "" : "   · download");
	}

	// Sheets: a page over the window's content, for New Profile and Profile Options.

	Panel OpenSheet(string heading, int height)
	{
		CloseSheet();
		sheet = new Panel { Bounds = new Rectangle(2, TitleHeight + 2, Width - 4, Height - TitleHeight - 4), BackColor = Theme.Back };
		var box = new Panel { Bounds = new Rectangle((sheet.Width - 520) / 2, (sheet.Height - height) / 2, 520, height), BackColor = Theme.Slot };
		box.Paint += (s, e) => { using (var pen = new Pen(Theme.Gold, 2)) e.Graphics.DrawRectangle(pen, 1, 1, box.Width - 2, box.Height - 2); };
		box.Controls.Add(new Label { Text = heading, Font = Theme.Title(22), ForeColor = Theme.GoldBright, AutoSize = true, Location = new Point(24, 18), BackColor = Theme.Slot });
		sheet.Controls.Add(box);
		Controls.Add(sheet);
		sheet.BringToFront();
		return box;
	}

	void CloseSheet()
	{
		if (sheet == null) return;
		Controls.Remove(sheet);
		sheet.Dispose();
		sheet = null;
	}

	static Label Field(Panel box, string text, int y)
	{
		var label = new Label { Text = text, Font = Theme.Body(14), ForeColor = Theme.Dim, AutoSize = true, Location = new Point(24, y), BackColor = Theme.Slot };
		box.Controls.Add(label);
		return label;
	}

	static TextBox NameBox(Panel box, string text, int y)
	{
		var input = new TextBox { Text = text, Bounds = new Rectangle(24, y, 472, 30), Font = Theme.Body(16), BackColor = Theme.Back, ForeColor = Theme.Text, BorderStyle = BorderStyle.FixedSingle, MaxLength = 32 };
		box.Controls.Add(input);
		return input;
	}

	// A drop-down of the versions; `picked` holds the one chosen.
	GiltButton VersionPicker(Panel box, int y, string start, Action<string> picked)
	{
		var button = new GiltButton(start != "" ? VersionLabel(start) + "   ▾" : "Pick a version   ▾", Theme.Body(15, true)) { Bounds = new Rectangle(24, y, 472, 34), TextColor = Theme.GoldBright };
		var menu = DropMenu();
		Dropdown(button, menu, () =>
		{
			menu.Items.Clear();
			foreach (var version in AllVersions())
			{
				var chosen = version;
				var item = new ToolStripMenuItem(VersionLabel(version)) { ForeColor = Theme.Text };
				item.Click += (s2, e2) => { button.Text = VersionLabel(chosen) + "   ▾"; picked(chosen); };
				menu.Items.Add(item);
			}
			if (menu.Items.Count == 0) menu.Items.Add(new ToolStripMenuItem("No versions found") { Enabled = false });
		});
		box.Controls.Add(button);
		return button;
	}

	GiltButton SheetButton(Panel box, string text, int x, int y, int w)
	{
		var button = new GiltButton(text, Theme.Body(15)) { Bounds = new Rectangle(x, y, w, 38) };
		box.Controls.Add(button);
		return button;
	}

	void OpenNewProfile()
	{
		var box = OpenSheet("NEW PROFILE", 300);
		Field(box, "Name", 70);
		var name = NameBox(box, "New Profile", 92);
		Field(box, "Version", 136);
		var version = AllVersions().FirstOrDefault() ?? "";
		VersionPicker(box, 158, version, v => version = v);
		var note = Field(box, "Its characters and options are its own; turn mods on for it in Mods.", 202);
		var create = SheetButton(box, "Create", 24, 238, 228);
		var cancel = SheetButton(box, "Cancel", 268, 238, 228);
		cancel.Click += (s, e) => CloseSheet();
		create.Click += async (s, e) =>
		{
			var text = name.Text.Trim();
			if (text == "") { note.Text = "Give it a name."; return; }
			if (version == "") { note.Text = "Pick a version (none found yet)."; return; }
			var profile = new Profile { Id = NewId(text), Name = text, Version = version };
			profiles.Add(profile);
			current = profile;
			SaveProfiles();
			CloseSheet();
			Refresh_();
			if (!installed.ContainsKey(version)) await InstallVersion(version);
			SetStatus("Profile " + profile.Name + " made, on " + version + ".");
		};
		name.SelectAll();
		name.Focus();
	}

	void OpenOptions()
	{
		if (current == null) return;
		var profile = current;
		var box = OpenSheet("PROFILE OPTIONS", 490);
		Field(box, "Name", 70);
		var name = NameBox(box, profile.Name, 92);
		Field(box, "Version", 136);
		var version = profile.Version;
		var note = Field(box, "", 242);
		note.ForeColor = Theme.Text;
		var picker = VersionPicker(box, 158, version, v =>
		{
			version = v;
			note.Text = Compare(v, profile.Version) < 0 ? "An older version may not open this profile's characters." : "";
		});
		var newest = AllVersions().FirstOrDefault() ?? "";
		var update = SheetButton(box, "Update to " + newest, 24, 200, 472);
		update.Visible = newest != "" && Compare(newest, profile.Version) > 0;
		update.Click += (s, e) => { version = newest; picker.Text = VersionLabel(newest) + "   ▾"; note.Text = "Moves to " + newest + " when you press Done."; };
		var auto = new GiltCheck("Update to new versions automatically", Theme.Body(15)) { Bounds = new Rectangle(24, 268, 472, 26), Checked = profile.AutoUpdate, BackColor = Theme.Slot };
		box.Controls.Add(auto);
		var openSaves = SheetButton(box, "Open Saves Folder", 24, 304, 228);
		openSaves.Click += (s, e) => OpenFolder(SavesDir(profile));
		Field(box, "Game files, for every profile", 354);
		var where = new Label { Text = root, Font = Theme.Body(13), ForeColor = Theme.Text, AutoEllipsis = true, Bounds = new Rectangle(24, 378, 306, 24), BackColor = Theme.Slot };
		box.Controls.Add(where);
		var move = SheetButton(box, "Move...", 346, 370, 150);
		move.Click += async (s, e) =>
		{
			var target = PickFolder(root);
			if (target == null) return;
			var problem = InstallFolder.Problem(target, root);
			if (problem != "") { note.Text = problem; return; }
			if (busy) { note.Text = "Wait until the download is done."; return; }
			CloseSheet();
			await MoveInstall(target);
		};
		var done = SheetButton(box, "Done", 24, 430, 150);
		var cancel = SheetButton(box, "Cancel", 185, 430, 150);
		var delete = SheetButton(box, "Delete Profile", 346, 430, 150);
		delete.TextColor = Color.FromArgb(220, 120, 100);
		delete.Visible = profile.Id != MainId;
		var deleting = false;
		delete.Click += (s, e) =>
		{
			if (!deleting)
			{
				deleting = true;
				note.Text = "Delete " + profile.Name + "? Its characters go to the Recycle Bin. Click again to delete.";
				return;
			}
			DeleteProfile(profile);
			CloseSheet();
		};
		cancel.Click += (s, e) => CloseSheet();
		done.Click += async (s, e) =>
		{
			var text = name.Text.Trim();
			if (text != "") profile.Name = text;
			profile.AutoUpdate = auto.Checked;
			var changed = version != "" && version != profile.Version;
			if (changed) profile.Version = version;
			SaveProfiles();
			CloseSheet();
			Refresh_();
			if (changed && !installed.ContainsKey(version)) await InstallVersion(version);
			if (changed) { SetStatus(profile.Name + " now plays " + version + "."); Prune(); }
		};
	}

	// The mods in mods/, each turned on or off for the profile.
	void OpenMods()
	{
		if (current == null) return;
		var profile = current;
		var files = ModFiles();
		var rows = Math.Max(1, Math.Min(files.Count, 7));
		// Heading, the list, two rows of buttons.
		var box = OpenSheet("MODS", 92 + rows * 44 + 24 + 48 + 38 + 24);
		Field(box, "Turned on for " + profile.Name + ". They load in name order: a later one wins.", 62);
		var checks = new List<GiltCheck>();
		var y = 92;
		if (files.Count == 0)
			Field(box, "No mods yet: put mods (folders, .zip or .pck) in the mods folder.", y).ForeColor = Theme.Text;
		const int row = 44;
		var list = new Panel { Bounds = new Rectangle(24, y, 472, rows * row), AutoScroll = files.Count > 7, BackColor = Theme.Slot };
		box.Controls.Add(list);
		// Content mods: their name, version, author, what they were made for,
		// and the mods they need that aren't ticked (worked out as ticks change).
		var infos = files.ToDictionary(f => f, f => ModInfo(f));
		var ids = new Dictionary<string, string>();
		foreach (var file in files)
			if (infos[file] != null) ids[file] = Field(infos[file], "id");
		Action notes = () =>
		{
			var on = new HashSet<string>(checks.Where(c => c.Checked).Select(c => (string)c.Tag).Where(ids.ContainsKey).Select(f => ids[f]));
			foreach (var check in checks)
			{
				var info = infos[(string)check.Tag];
				if (info == null) continue;
				var parts = new List<string>();
				var author = Field(info, "author");
				if (author != "") parts.Add("by " + author);
				var made = Field(info, "game");
				if (made != "" && profile.Version != "" && Compare(made, profile.Version) < 0) parts.Add("made for " + made);
				var needs = new List<string>();
				var requires = info.ContainsKey("requires") ? info["requires"] as IEnumerable : null;
				if (requires != null && !(requires is string))
					foreach (var need in requires.Cast<object>().Select(r => r.ToString()))
						if (!on.Contains(need))
						{
							var named = files.FirstOrDefault(f => ids.ContainsKey(f) && ids[f] == need);
							needs.Add(named != null && Field(infos[named], "name") != "" ? Field(infos[named], "name") : need);
						}
				check.NoteWarns = needs.Count > 0 && check.Checked;
				if (needs.Count > 0) parts.Add("needs " + string.Join(", ", needs));
				check.Note = parts.Count > 0 ? string.Join("  ·  ", parts) : (Field(info, "description") != "" ? Field(info, "description") : " ");
				check.Invalidate();
			}
		};
		for (var i = 0; i < files.Count; i++)
		{
			var info = infos[files[i]];
			string text;
			if (info != null)
				text = (Field(info, "name") != "" ? Field(info, "name") : files[i]) + (Field(info, "version") != "" ? "   " + Field(info, "version") : "");
			else
			{
				var size = new FileInfo(Path.Combine(ModsDir, files[i])).Length;
				text = files[i] + "   (" + (size < 1 << 20 ? Math.Max(1, size >> 10) + " KB" : (size / 1048576.0).ToString("0.0") + " MB") + ")";
			}
			var check = new GiltCheck(text, Theme.Body(15))
				{ Bounds = new Rectangle(0, i * row, 450, row - 4), Checked = profile.Mods.Contains(files[i]), BackColor = Theme.Slot };
			check.Tag = files[i];
			check.Toggled += (s, e) => notes();
			checks.Add(check);
			list.Controls.Add(check);
		}
		notes();
		var buttonsY = y + rows * row + 24;
		var open = SheetButton(box, "Open Mods Folder", 24, buttonsY, 150);
		open.Click += (s, e) => { OpenFolder(ModsDir); };
		var guide = SheetButton(box, "Modding Guide", 185, buttonsY, 150);
		guide.Click += (s, e) => OpenGuide();
		var reload = SheetButton(box, "Refresh", 346, buttonsY, 150);
		reload.Click += (s, e) => OpenMods();
		var done = SheetButton(box, "Done", 24, buttonsY + 48, 228);
		var cancel = SheetButton(box, "Cancel", 268, buttonsY + 48, 228);
		cancel.Click += (s, e) => CloseSheet();
		done.Click += (s, e) =>
		{
			profile.Mods = checks.Where(c => c.Checked).Select(c => (string)c.Tag).ToList();
			SaveProfiles();
			CloseSheet();
			Refresh_();
			SetStatus(profile.Mods.Count == 0 ? "No mods on for " + profile.Name + "." : profile.Mods.Count + " mod" + (profile.Mods.Count == 1 ? "" : "s") + " on for " + profile.Name + ".");
		};
	}

	// The install: picking where it goes on the first run, and moving it.

	void OpenInstall()
	{
		var box = OpenSheet("INSTALL AI RPG", 320);
		Field(box, "Where to put the game", 70);
		var path = new TextBox { Text = InstallFolder.Default, Bounds = new Rectangle(24, 94, 340, 30), Font = Theme.Body(14), BackColor = Theme.Back, ForeColor = Theme.Text, BorderStyle = BorderStyle.FixedSingle };
		box.Controls.Add(path);
		var browse = SheetButton(box, "Browse...", 376, 90, 120);
		browse.Click += (s, e) => { var picked = PickFolder(path.Text); if (picked != null) path.Text = picked; };
		var shortcuts = new GiltCheck("Add shortcuts to the desktop and Start menu", Theme.Body(15)) { Bounds = new Rectangle(24, 140, 472, 26), Checked = true, BackColor = Theme.Slot };
		box.Controls.Add(shortcuts);
		var note = Field(box, "Your characters are kept in your user folder, not here.", 182);
		var install = SheetButton(box, "Install", 24, 256, 228);
		var quit = SheetButton(box, "Quit", 268, 256, 228);
		quit.Click += (s, e) => Close();
		install.Click += async (s, e) =>
		{
			var target = path.Text.Trim();
			var problem = InstallFolder.Problem(target, null);
			if (problem != "") { note.Text = problem; note.ForeColor = Theme.Text; return; }
			try { SetUpInstall(target, shortcuts.Checked); }
			catch (Exception problemMaking) { note.Text = "Couldn't install there: " + problemMaking.Message; note.ForeColor = Theme.Text; return; }
			CloseSheet();
			Begin();
			await Start();
		};
		TakeShot();
	}

	// A folder for the game from the folder dialog: the one picked if it's
	// empty or already the game's, else "AI RPG" inside it.
	string PickFolder(string start)
	{
		using (var dialog = new FolderBrowserDialog { Description = "Where to put the game's files", ShowNewFolderButton = true })
		{
			var near = start;
			while (!string.IsNullOrEmpty(near) && !Directory.Exists(near)) near = Path.GetDirectoryName(near);
			if (!string.IsNullOrEmpty(near)) dialog.SelectedPath = near;
			if (dialog.ShowDialog(this) != DialogResult.OK) return null;
			var picked = dialog.SelectedPath;
			var empty = !Directory.EnumerateFileSystemEntries(picked).Any();
			if (empty || InstallFolder.IsInstall(picked) || Path.GetFileName(picked).Equals("AI RPG", StringComparison.OrdinalIgnoreCase)) return picked;
			return Path.Combine(picked, "AI RPG");
		}
	}

	// Makes the folder the install: this launcher copied into it as AI RPG.exe,
	// the folder recorded, shortcuts made if wanted.
	void SetUpInstall(string folder, bool shortcuts)
	{
		folder = Path.GetFullPath(folder);
		Directory.CreateDirectory(folder);
		var me = Application.ExecutablePath;
		var copy = Path.Combine(folder, InstallFolder.ExeName);
		if (!string.Equals(Path.GetFullPath(me), copy, StringComparison.OrdinalIgnoreCase)) File.Copy(me, copy, true);
		InstallFolder.Record(folder);
		if (shortcuts) InstallFolder.MakeShortcuts(copy, true);
		root = folder;
	}

	// Moves every file of the install to the folder (an empty or new one), the
	// running launcher copied; a launcher inside the old install starts the new
	// copy, which clears what's left of the old folder.
	async Task MoveInstall(string target)
	{
		target = Path.GetFullPath(target);
		var from = root;
		var me = Path.GetFullPath(Application.ExecutablePath);
		var meInside = string.Equals(Path.GetDirectoryName(me), from, StringComparison.OrdinalIgnoreCase);
		busy = true;
		Refresh_();
		SetStatus("Moving the game to " + target + "...");
		string problem = null;
		await Task.Run(() =>
		{
			try { InstallFolder.MoveAll(from, target, me); }
			catch (Exception e) { problem = e.Message; }
		});
		busy = false;
		if (problem != null)
		{
			Refresh_();
			SetStatus("Couldn't move the game, so it stayed where it was: " + problem);
			return;
		}
		InstallFolder.Record(target);
		var copy = Path.Combine(target, InstallFolder.ExeName);
		if (!File.Exists(copy)) File.Copy(me, copy);
		InstallFolder.MakeShortcuts(copy, false);
		if (meInside)
		{
			try { File.Move(me, me + ".old"); } catch { }
			Process.Start(new ProcessStartInfo(copy, "--cleanup=\"" + from + "\"") { WorkingDirectory = target });
			replaced = true;
			Close();
			return;
		}
		root = target;
		Scan();
		ReadProfiles();
		Refresh_();
		SetStatus("The game is now in " + target + ".");
	}

	// The modding guide (mods/MODDING.md, from the mod kit) in Notepad, as a
	// .md file often has nothing to open it; online when it isn't there yet.
	void OpenGuide()
	{
		var guide = Path.Combine(ModsDir, "MODDING.md");
		if (File.Exists(guide)) Process.Start("notepad.exe", "\"" + guide + "\"");
		else Process.Start("https://github.com/" + Repo + "/blob/main/docs/MODDING.md");
	}

	void OpenFolder(string folder)
	{
		Directory.CreateDirectory(folder);
		Process.Start("explorer.exe", "\"" + folder + "\"");
	}

	// A profile and its own folders (its characters to the Recycle Bin).
	void DeleteProfile(Profile profile)
	{
		foreach (var folder in new[] { SavesDir(profile) })
			if (Directory.Exists(folder))
				try { Microsoft.VisualBasic.FileIO.FileSystem.DeleteDirectory(folder, Microsoft.VisualBasic.FileIO.UIOption.OnlyErrorDialogs, Microsoft.VisualBasic.FileIO.RecycleOption.SendToRecycleBin); }
				catch { }
		profiles.Remove(profile);
		if (current == profile) current = profiles.FirstOrDefault();
		SaveProfiles();
		Prune();
		Refresh_();
		SetStatus("Profile " + profile.Name + " deleted.");
	}

	// What's installed.

	void Scan()
	{
		installed.Clear();
		if (Directory.Exists(VersionsDir))
			foreach (var folder in Directory.GetDirectories(VersionsDir))
			{
				var manifest = ReadManifest(Path.Combine(folder, "manifest.json"));
				if (manifest != null && Str(manifest, "version") == Path.GetFileName(folder))
					installed[Path.GetFileName(folder)] = manifest;
			}
	}

	string Newest() { return Ordered(installed.Keys).FirstOrDefault() ?? ""; }

	Dictionary<string, object> ReadManifest(string path)
	{
		try { return File.Exists(path) ? json.Deserialize<Dictionary<string, object>>(File.ReadAllText(path)) : null; }
		catch { return null; }
	}

	static string Str(Dictionary<string, object> d, string key)
	{
		object value;
		return d != null && d.TryGetValue(key, out value) && value != null ? value.ToString() : "";
	}

	static long PackSize(Dictionary<string, object> pack) { long size; return long.TryParse(Str(pack, "size"), out size) ? size : 0; }

	static IEnumerable<Dictionary<string, object>> Packs(Dictionary<string, object> manifest)
	{
		var list = manifest != null && manifest.ContainsKey("packs") ? manifest["packs"] as ArrayList : null;
		return list == null ? Enumerable.Empty<Dictionary<string, object>>() : list.Cast<Dictionary<string, object>>();
	}

	static int Compare(string a, string b)
	{
		var pa = a.TrimStart('v').Split('.');
		var pb = b.TrimStart('v').Split('.');
		for (var i = 0; i < Math.Max(pa.Length, pb.Length); i++)
		{
			int x = 0, y = 0;
			if (i < pa.Length) int.TryParse(pa[i], out x);
			if (i < pb.Length) int.TryParse(pb[i], out y);
			if (x != y) return x > y ? 1 : -1;
		}
		return 0;
	}

	static List<string> Ordered(IEnumerable<string> versions)
	{
		var list = versions.Where(v => v != "").ToList();
		list.Sort((a, b) => Compare(b, a));
		return list;
	}

	static string Sha256(string path)
	{
		using (var sha = SHA256.Create())
		using (var stream = File.OpenRead(path))
			return BitConverter.ToString(sha.ComputeHash(stream)).Replace("-", "").ToLowerInvariant();
	}

	// Starting up: tidy, look for the releases, fetch the newest for the
	// profiles that follow updates.

	// Left by an update of the launcher, or by the old single-pack game.
	void Tidy()
	{
		foreach (var folder in new[] { root, Path.GetDirectoryName(Application.ExecutablePath) })
			foreach (var old in Directory.GetFiles(folder, "*.old")) try { File.Delete(old); } catch { }
		var moved = args.FirstOrDefault(a => a.StartsWith("--cleanup="));
		if (moved != null) InstallFolder.ClearOld(moved.Substring(10));
		var oldPack = Path.Combine(root, Path.GetFileNameWithoutExtension(Application.ExecutablePath) + ".pck");
		if (File.Exists(oldPack)) try { File.Delete(oldPack); } catch { }
	}

	async Task Start()
	{
		await CheckLatest();
		if (replaced) return;
		foreach (var arg in args)
		{
			if (arg == "--open=new") OpenNewProfile();
			if (arg == "--open=options") OpenOptions();
			if (arg == "--open=mods") OpenMods();

		}
		var moveTo = args.FirstOrDefault(a => a.StartsWith("--move-to="));
		if (moveTo != null && InstallFolder.Problem(moveTo.Substring(10), root) == "") await MoveInstall(moveTo.Substring(10));
		if (replaced) return;
		TakeShot();
		if (args.Contains("--auto-play") && !busy) await Play();
	}

	void TakeShot()
	{
		foreach (var arg in args)
			if (arg.StartsWith("--shot="))
			{
				Application.DoEvents();
				using (var image = new Bitmap(Width, Height))
				{
					DrawToBitmap(image, new Rectangle(0, 0, Width, Height));
					// Windows draws overlapping children in reverse: the open sheet last.
					if (sheet != null) sheet.DrawToBitmap(image, sheet.Bounds);
					image.Save(arg.Substring(7));
				}
			}
	}

	// The releases: from GitHub (each with a manifest.json asset), or for
	// tests from AI_RPG_PACK_SOURCE (release folders, ';' between them).
	async Task FindReleases()
	{
		available.Clear();
		var source = Environment.GetEnvironmentVariable(SourceEnv);
		if (!string.IsNullOrEmpty(source))
		{
			foreach (var folder in source.Split(';').Where(f => f.Trim() != ""))
			{
				var manifest = ReadManifest(Path.Combine(folder.Trim(), "manifest.json"));
				if (manifest != null) available[Str(manifest, "version")] = folder.Trim();
			}
			return;
		}
		var request = new HttpRequestMessage(HttpMethod.Get, ReleasesUrl);
		request.Headers.Accept.ParseAdd("application/vnd.github+json");
		var response = await http.SendAsync(request);
		var releases = json.Deserialize<ArrayList>(await response.Content.ReadAsStringAsync());
		foreach (Dictionary<string, object> release in releases)
		{
			if (release.ContainsKey("draft") && (bool)release["draft"]) continue;
			foreach (Dictionary<string, object> asset in (ArrayList)release["assets"])
				if (Str(asset, "name") == "manifest.json")
					available[Str(release, "tag_name").TrimStart('v')] = Str(asset, "browser_download_url");
		}
	}

	async Task<Dictionary<string, object>> FetchManifest(string version)
	{
		string where;
		if (!available.TryGetValue(version, out where)) return null;
		if (!where.StartsWith("http")) return ReadManifest(Path.Combine(where, "manifest.json"));
		try { return json.Deserialize<Dictionary<string, object>>(await http.GetStringAsync(where)); }
		catch { return null; }
	}

	async Task CheckLatest()
	{
		if (checking || busy) return;
		checking = true;
		try { await CheckLatestNow(); }
		finally
		{
			checking = false;
			Refresh_();
		}
	}

	async Task CheckLatestNow()
	{
		SetStatus("Looking for updates...");
		Refresh_();
		try { await FindReleases(); } catch { available.Clear(); }
		var newestOut = Ordered(available.Keys).FirstOrDefault() ?? "";
		latest = newestOut != "" ? await FetchManifest(newestOut) : null;
		if (latest == null)
		{
			SetStatus(installed.Count == 0 || available.Count == 0 ? "Couldn't reach the update server." : "Ready.");
			return;
		}
		if (await UpdateLauncher()) return;
		// The newest is fetched for the profiles that follow updates (and a
		// first install's Main), which then move to it.
		var following = profiles.Where(p => p.AutoUpdate || p.Version == "").ToList();
		if (following.Count > 0 && (Newest() == "" || Compare(newestOut, Newest()) > 0) && !installed.ContainsKey(newestOut))
		{
			if (!await Install(latest)) return;
		}
		var moved = false;
		foreach (var profile in following)
			if (installed.ContainsKey(newestOut) && (profile.Version == "" || Compare(newestOut, profile.Version) > 0))
			{
				profile.Version = newestOut;
				moved = true;
			}
		SaveProfiles();
		if (moved) Prune();
		await EnsureModKit(latest);
		Refresh_();
		ShowNewestNotes();
		NoteUpdates();
	}

	// The release's mod kit (mod_kit in its manifest: mods/'s README, the
	// modding guide and the example content mod), unpacked into mods/ when it
	// differs from the one last unpacked (mods/.mod_kit holds its sha256). The
	// README and guide are replaced; an example mod is only added where there's
	// no folder of its name, so a player's changes to it are kept. Nothing is
	// said if it can't be fetched: it's tried again next time.
	async Task EnsureModKit(Dictionary<string, object> manifest)
	{
		var kit = manifest != null && manifest.ContainsKey("mod_kit") ? manifest["mod_kit"] as Dictionary<string, object> : null;
		if (kit == null || Str(kit, "file") == "") return;
		var sha = Str(kit, "sha256");
		var mark = Path.Combine(ModsDir, ".mod_kit");
		try { if (File.Exists(mark) && File.ReadAllText(mark).Trim() == sha) return; } catch { return; }
		Directory.CreateDirectory(ModsDir);
		var part = Path.Combine(ModsDir, ".mod_kit.part");
		try
		{
			if (await GetFile(Str(manifest, "version"), Str(kit, "file"), part, null) != "" || Sha256(part) != sha) return;
			var folders = new HashSet<string>(Directory.GetDirectories(ModsDir).Select(Path.GetFileName), StringComparer.OrdinalIgnoreCase);
			var full = Path.GetFullPath(ModsDir) + Path.DirectorySeparatorChar;
			using (var zip = ZipFile.OpenRead(part))
				foreach (var entry in zip.Entries)
				{
					var name = entry.FullName.Replace('\\', '/').TrimStart('/');
					if (name == "" || name.EndsWith("/")) continue;
					var slash = name.IndexOf('/');
					if (slash > 0 && folders.Contains(name.Substring(0, slash))) continue;
					var dest = Path.GetFullPath(Path.Combine(ModsDir, name.Replace('/', Path.DirectorySeparatorChar)));
					if (!dest.StartsWith(full, StringComparison.OrdinalIgnoreCase)) continue;
					Directory.CreateDirectory(Path.GetDirectoryName(dest));
					entry.ExtractToFile(dest, true);
				}
			File.WriteAllText(mark, sha);
		}
		catch { }
		finally { try { if (File.Exists(part)) File.Delete(part); } catch { } }
	}

	// The status line: ready, or a newer version this profile could move to.
	void NoteUpdates()
	{
		if (busy || current == null) return;
		var newest = AllVersions().FirstOrDefault() ?? "";
		if (newest != "" && Compare(newest, current.Version) > 0)
			SetStatus("Version " + newest + " is out. Update this profile in Profile Options.", 1);
		else
			SetStatus(installed.ContainsKey(current.Version) ? "Up to date." : "Ready.", 1);
	}

	// A release with a launcher of its own (its launcher_id differing): it's
	// fetched beside this one, swapped in (Windows lets a running program
	// rename its own file) and started. Returns whether it restarted.
	async Task<bool> UpdateLauncher()
	{
		var wanted = Str(latest, "launcher_sha256");
		var me = Application.ExecutablePath;
		// The compiler doesn't make the same bytes twice, so launchers are
		// told apart by their source's fingerprint, built into each.
		var id = Str(latest, "launcher_id");
		if (wanted == "" || id == "" || id == OwnId()) return false;
		SetStatus("Updating the launcher...");
		var fresh = me + ".new";
		var problem = await GetFile(Str(latest, "version"), LauncherAsset, fresh, null);
		if (problem != "" || Sha256(fresh) != wanted)
		{
			if (File.Exists(fresh)) File.Delete(fresh);
			return false;
		}
		File.Move(me, me + ".old");
		File.Move(fresh, me);
		replaced = true;
		Process.Start(me, string.Join(" ", args.Select(a => "\"" + a + "\"")));
		Close();
		return true;
	}

	static string OwnId()
	{
		using (var stream = typeof(LauncherForm).Assembly.GetManifestResourceStream("LauncherId.txt"))
		{
			if (stream == null) return "";
			using (var reader = new StreamReader(stream))
				return reader.ReadToEnd().Trim();
		}
	}

	// A version on the server installed (for a profile that picked it).
	async Task<bool> InstallVersion(string version)
	{
		var manifest = await FetchManifest(version);
		if (manifest == null)
		{
			SetStatus("Version " + version + " couldn't be found on the server.");
			return false;
		}
		return await Install(manifest);
	}

	// A version: each pack copied from an installed version with the same
	// one, else fetched; each checked. The engine too, when it needs another.
	async Task<bool> Install(Dictionary<string, object> manifest)
	{
		busy = true;
		Refresh_();
		var version = Str(manifest, "version");
		var target = Path.Combine(VersionsDir, version);
		var part = target + ".part";
		Directory.CreateDirectory(part);
		var wanted = PacksToKeep(manifest);
		long total = wanted.Sum(p => PackSize(p)), done = 0;
		foreach (var pack in wanted)
		{
			var started = done;
			var problem = await GetPack(manifest, pack, Path.Combine(part, Str(pack, "file")),
				bytes => SetStatus("Installing " + version + ": " + Str(pack, "name"), (started + bytes) / (double)Math.Max(total, 1)));
			if (problem != "")
			{
				try { Directory.Delete(part, true); } catch { }
				busy = false;
				SetStatus(problem);
				Refresh_();
				return false;
			}
			done += PackSize(pack);
		}
		var engineProblem = await EnsureEngine(manifest);
		if (engineProblem != "")
		{
			try { Directory.Delete(part, true); } catch { }
			busy = false;
			SetStatus(engineProblem);
			Refresh_();
			return false;
		}
		File.WriteAllText(Path.Combine(part, "manifest.json"), json.Serialize(manifest));
		if (Directory.Exists(target)) Directory.Delete(target, true);
		Directory.Move(part, target);
		busy = false;
		SetStatus("Installed " + version + ".", 1);
		Scan();
		Refresh_();
		return true;
	}

	// Its boot, game and core packs, and its continents: those the newest
	// installed version has, or all on a fresh install.
	List<Dictionary<string, object>> PacksToKeep(Dictionary<string, object> manifest)
	{
		var newest = Ordered(installed.Keys).FirstOrDefault();
		var continents = new HashSet<string>();
		if (newest != null)
			foreach (var pack in Packs(installed[newest]))
				if (Str(pack, "kind") == "continent" && File.Exists(Path.Combine(VersionsDir, newest, Str(pack, "file"))))
					continents.Add(Str(pack, "continent"));
		return Packs(manifest).Where(p => Str(p, "kind") != "continent" || newest == null || continents.Contains(Str(p, "continent"))).ToList();
	}

	async Task<string> GetPack(Dictionary<string, object> manifest, Dictionary<string, object> pack, string path, Action<long> progress)
	{
		var sha = Str(pack, "sha256");
		foreach (var have in installed)
			foreach (var other in Packs(have.Value))
				if (Str(other, "sha256") == sha)
				{
					var from = Path.Combine(VersionsDir, have.Key, Str(other, "file"));
					if (File.Exists(from))
					{
						File.Copy(from, path, true);
						if (progress != null) progress(PackSize(pack));
						return "";
					}
				}
		var problem = await GetFile(Str(manifest, "version"), Str(pack, "file"), path, progress);
		if (problem != "") return problem;
		if (Sha256(path) != sha)
		{
			File.Delete(path);
			return Str(pack, "file") + " came down damaged; try again.";
		}
		return "";
	}

	// A release's asset: from its test source folder, else downloaded.
	async Task<string> GetFile(string version, string name, string path, Action<long> progress)
	{
		string where;
		if (available.TryGetValue(version, out where) && !where.StartsWith("http"))
		{
			var from = Path.Combine(where, name);
			if (!File.Exists(from)) return name + " isn't in the pack source.";
			File.Copy(from, path, true);
			if (progress != null) progress(new FileInfo(path).Length);
			return "";
		}
		try
		{
			using (var response = await http.GetAsync(string.Format(AssetUrl, version, name), HttpCompletionOption.ResponseHeadersRead))
			{
				if (!response.IsSuccessStatusCode) return "The download failed (" + (int)response.StatusCode + ").";
				using (var input = await response.Content.ReadAsStreamAsync())
				using (var output = File.Create(path))
				{
					var buffer = new byte[1 << 16];
					long got = 0;
					int read;
					while ((read = await input.ReadAsync(buffer, 0, buffer.Length)) > 0)
					{
						await output.WriteAsync(buffer, 0, read);
						got += read;
						if (progress != null) progress(got);
					}
				}
			}
			return "";
		}
		catch (Exception)
		{
			if (File.Exists(path)) File.Delete(path);
			return "The download failed (no connection).";
		}
	}

	// The engine the version was built with: unpacked from its bootstrap zip
	// into engine/ when what's there (engine/engine.txt) differs.
	async Task<string> EnsureEngine(Dictionary<string, object> manifest)
	{
		var wanted = Str(manifest, "engine");
		var mark = Path.Combine(EngineDir, "engine.txt");
		var have = File.Exists(mark) ? File.ReadAllText(mark).Trim() : "";
		if (EngineExe() != null && (wanted == "" || have == wanted)) return "";
		var version = Str(manifest, "version");
		var zipName = "AI-RPG-v" + version + "-windows.zip";
		var zipPath = Path.Combine(root, zipName + ".part");
		var problem = await GetFile(version, zipName, zipPath, bytes => SetStatus("Fetching the engine for " + version + "...", Math.Min(1, bytes / 40e6)));
		if (problem != "") return problem;
		try
		{
			Directory.CreateDirectory(EngineDir);
			using (var zip = ZipFile.OpenRead(zipPath))
				foreach (var entry in zip.Entries)
				{
					var name = entry.FullName.Replace('\\', '/');
					var at = name.IndexOf("/engine/");
					if (at < 0 || !name.EndsWith(".exe", StringComparison.OrdinalIgnoreCase)) continue;
					entry.ExtractToFile(Path.Combine(EngineDir, Path.GetFileName(name)), true);
				}
			File.WriteAllText(mark, wanted);
		}
		catch (Exception e) { return "The engine couldn't be unpacked (" + e.Message + ")."; }
		finally { if (File.Exists(zipPath)) File.Delete(zipPath); }
		return EngineExe() != null ? "" : "The engine wasn't in the download.";
	}

	string EngineExe()
	{
		if (!Directory.Exists(EngineDir)) return null;
		return Directory.GetFiles(EngineDir, "*.exe").Where(f => !f.EndsWith(".console.exe", StringComparison.OrdinalIgnoreCase)).FirstOrDefault();
	}

	// Keeps the versions a profile plays, and the newest.
	void Prune()
	{
		var keep = new HashSet<string>(profiles.Select(p => p.Version)) { Newest() };
		foreach (var version in installed.Keys.ToList())
			if (!keep.Contains(version))
				try { Directory.Delete(Path.Combine(VersionsDir, version), true); } catch { }
		Scan();
	}

	async Task VerifyFiles()
	{
		if (current == null || !installed.ContainsKey(current.Version)) return;
		var version = current.Version;
		busy = true;
		Refresh_();
		var manifest = installed[version];
		var packs = Packs(manifest).ToList();
		var bad = 0;
		for (var i = 0; i < packs.Count; i++)
		{
			var pack = packs[i];
			var path = Path.Combine(VersionsDir, version, Str(pack, "file"));
			SetStatus("Checking " + Str(pack, "name") + "...", i / (double)packs.Count);
			var good = await Task.Run(() => File.Exists(path) ? Sha256(path) == Str(pack, "sha256") : Str(pack, "kind") == "continent");
			if (good) continue;
			bad++;
			if (File.Exists(path)) File.Delete(path);
			var problem = await GetPack(manifest, pack, path, null);
			if (problem != "")
			{
				busy = false;
				SetStatus(problem);
				Refresh_();
				return;
			}
		}
		busy = false;
		SetStatus(bad == 0 ? "All files are good." : "Repaired " + bad + " file" + (bad == 1 ? "." : "s."), 1);
		Refresh_();
	}

	// Puts the profile's version's boot pack beside the engine (its settings
	// and class list must match its packs) and starts the game in the
	// profile's own folders.
	async Task Play()
	{
		if (current == null) return;
		var profile = current;
		if (!installed.ContainsKey(profile.Version) && !await InstallVersion(profile.Version)) return;
		var problem = await EnsureEngine(installed[profile.Version]);
		var engine = EngineExe();
		if (problem != "" || engine == null)
		{
			SetStatus(problem != "" ? problem : "The engine is missing; try Verify Files.");
			return;
		}
		var boot = Path.Combine(VersionsDir, profile.Version, "boot.pck");
		var mainPack = Path.Combine(EngineDir, Path.GetFileNameWithoutExtension(engine) + ".pck");
		try
		{
			if (File.Exists(boot) && (!File.Exists(mainPack) || Sha256(boot) != Sha256(mainPack)))
				File.Copy(boot, mainPack, true);
		}
		catch
		{
			SetStatus("Couldn't switch to version " + profile.Version + " (is the game still running?).");
			return;
		}
		var game = new StringBuilder("-- --launched --version=" + profile.Version + " --launcher-profile=" + profile.Id);
		// The profile's mods that are still there, in name order.
		foreach (var mod in ModFiles().Where(m => profile.Mods.Contains(m)))
			game.Append(" \"--mod=" + mod + "\"");
		var passing = Array.IndexOf(args, "--");
		if (passing >= 0)
			for (var i = passing + 1; i < args.Length; i++)
				game.Append(" \"" + args[i] + "\"");
		Process.Start(new ProcessStartInfo(engine, game.ToString()) { WorkingDirectory = EngineDir, UseShellExecute = false });
		Close();
	}
}


// Where the game is installed, and moving it.
static class InstallFolder
{
	public const string ExeName = "AI RPG.exe";

	public static string Default
	{
		get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Programs", "AI RPG"); }
	}

	// Tests put the record and shortcuts in a folder of their own.
	static string TestHome
	{
		get { return Environment.GetEnvironmentVariable("AI_RPG_LAUNCHER_TEST_HOME") ?? ""; }
	}

	static string RecordPath
	{
		get { return Path.Combine(TestHome != "" ? TestHome : Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "AI RPG", "install.txt"); }
	}

	// A folder already holding the game (or a launcher's beginnings of it).
	public static bool IsInstall(string folder)
	{
		return File.Exists(Path.Combine(folder, "profiles.json")) || Directory.Exists(Path.Combine(folder, "engine")) || Directory.Exists(Path.Combine(folder, "versions"));
	}

	// The launcher's own folder when it's an install, else the recorded one,
	// else null (the first run).
	public static string Find(string[] args)
	{
		var here = Path.GetDirectoryName(Application.ExecutablePath);
		if (IsInstall(here) || args.Any(a => a.StartsWith("--cleanup="))) return here;
		try
		{
			if (File.Exists(RecordPath))
			{
				var recorded = File.ReadAllText(RecordPath).Trim();
				if (recorded != "" && Directory.Exists(recorded) && IsInstall(recorded)) return recorded;
			}
		}
		catch { }
		return null;
	}

	public static void Record(string folder)
	{
		Directory.CreateDirectory(Path.GetDirectoryName(RecordPath));
		File.WriteAllText(RecordPath, folder);
	}

	// What's wrong with putting the game in the folder, or "".
	public static string Problem(string folder, string current)
	{
		if (string.IsNullOrWhiteSpace(folder)) return "Pick a folder.";
		string full;
		try { full = Path.GetFullPath(folder.Trim()); }
		catch { return "That isn't a folder's path."; }
		if (!Path.IsPathRooted(folder.Trim())) return "Give the whole path, such as C:\\Games\\AI RPG.";
		if (current != null)
		{
			var here = Path.GetFullPath(current).TrimEnd('\\');
			if (string.Equals(full.TrimEnd('\\'), here, StringComparison.OrdinalIgnoreCase)) return "The game is already there.";
			if (full.StartsWith(here + "\\", StringComparison.OrdinalIgnoreCase)) return "Pick a folder outside the game's own.";
		}
		if (Directory.Exists(full) && Directory.EnumerateFileSystemEntries(full).Any() && (current != null || !IsInstall(full)))
			return "That folder has other files in it: pick an empty or new one.";
		try
		{
			Directory.CreateDirectory(full);
			var test = Path.Combine(full, ".write_test");
			File.WriteAllText(test, "");
			File.Delete(test);
		}
		catch { return "The game can't be written there: pick another folder."; }
		return "";
	}

	// Moves the install's files to an empty folder, all or none: on one drive
	// each moved and moved back if one can't be; across drives all copied
	// first, the originals deleted only once every copy is made. The running
	// launcher (and old launchers) stay behind.
	public static void MoveAll(string from, string to, string running)
	{
		Directory.CreateDirectory(to);
		var entries = Directory.EnumerateFileSystemEntries(from)
			.Where(e => !e.EndsWith(".old", StringComparison.OrdinalIgnoreCase) && !string.Equals(Path.GetFullPath(e), running, StringComparison.OrdinalIgnoreCase))
			.ToList();
		var sameDrive = string.Equals(Path.GetPathRoot(Path.GetFullPath(from)), Path.GetPathRoot(Path.GetFullPath(to)), StringComparison.OrdinalIgnoreCase);
		if (sameDrive)
		{
			var done = new List<string>();
			try
			{
				foreach (var entry in entries)
				{
					var dest = Path.Combine(to, Path.GetFileName(entry));
					if (Directory.Exists(entry)) Directory.Move(entry, dest); else File.Move(entry, dest);
					done.Add(entry);
				}
			}
			catch
			{
				foreach (var entry in done)
				{
					var dest = Path.Combine(to, Path.GetFileName(entry));
					try { if (Directory.Exists(dest)) Directory.Move(dest, entry); else File.Move(dest, entry); } catch { }
				}
				throw;
			}
			return;
		}
		try
		{
			foreach (var entry in entries) CopyEntry(entry, Path.Combine(to, Path.GetFileName(entry)));
		}
		catch
		{
			foreach (var entry in entries)
			{
				var dest = Path.Combine(to, Path.GetFileName(entry));
				try { if (Directory.Exists(dest)) Directory.Delete(dest, true); else if (File.Exists(dest)) File.Delete(dest); } catch { }
			}
			throw;
		}
		foreach (var entry in entries)
			try { if (Directory.Exists(entry)) Directory.Delete(entry, true); else File.Delete(entry); } catch { }
	}

	static void CopyEntry(string from, string to)
	{
		if (File.Exists(from)) { File.Copy(from, to); return; }
		Directory.CreateDirectory(to);
		foreach (var entry in Directory.EnumerateFileSystemEntries(from))
			CopyEntry(entry, Path.Combine(to, Path.GetFileName(entry)));
	}

	// After a move: the old folder held only the launcher that moved it (now
	// *.old); once that has quit, the file goes, and the folder if empty.
	public static void ClearOld(string folder)
	{
		Task.Run(async () =>
		{
			for (var tries = 0; tries < 20; tries++)
			{
				try
				{
					if (!Directory.Exists(folder)) return;
					foreach (var old in Directory.GetFiles(folder, "*.old")) File.Delete(old);
					foreach (var log in Directory.GetFiles(folder, "launcher_error.txt")) File.Delete(log);
					if (!Directory.EnumerateFileSystemEntries(folder).Any()) Directory.Delete(folder);
					return;
				}
				catch { }
				await Task.Delay(500);
			}
		});
	}

	// Desktop and Start menu shortcuts to the launcher: made when `make`, else
	// only those already there pointed at it.
	public static void MakeShortcuts(string target, bool make)
	{
		var places = new[] { Environment.SpecialFolder.DesktopDirectory, Environment.SpecialFolder.Programs };
		foreach (var place in places)
		{
			try
			{
				var link = Path.Combine(TestHome != "" ? Path.Combine(TestHome, place.ToString()) : Environment.GetFolderPath(place), "AI RPG.lnk");
				Directory.CreateDirectory(Path.GetDirectoryName(link));
				if (!make && !File.Exists(link)) continue;
				var shellType = Type.GetTypeFromProgID("WScript.Shell");
				var shell = Activator.CreateInstance(shellType);
				var shortcut = shellType.InvokeMember("CreateShortcut", BindingFlags.InvokeMethod, null, shell, new object[] { link });
				var type = shortcut.GetType();
				type.InvokeMember("TargetPath", BindingFlags.SetProperty, null, shortcut, new object[] { target });
				type.InvokeMember("WorkingDirectory", BindingFlags.SetProperty, null, shortcut, new object[] { Path.GetDirectoryName(target) });
				type.InvokeMember("IconLocation", BindingFlags.SetProperty, null, shortcut, new object[] { target + ",0" });
				type.InvokeMember("Description", BindingFlags.SetProperty, null, shortcut, new object[] { "AI RPG" });
				type.InvokeMember("Save", BindingFlags.InvokeMethod, null, shortcut, null);
			}
			catch { }
		}
	}
}
