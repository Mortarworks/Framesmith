// Framesmith by generalwrex. Created 2026-12-02.
// Read the LICENSE file before using any of this code.
// Framesmith Companion: reads Framesmith's saved data (WTF\Account\...\SavedVariables\Framesmith.lua)
// and writes the addons you saved there with "Save for the Windows companion" into Interface\AddOns.
// The saved data is read as plain table text: nothing in it runs. Built with Windows' own C#
// compiler (build.ps1), no downloads.
//
// Command line (for scripts and tests):
//   FramesmithCompanion.exe --list <Framesmith.lua> --report <out.txt>
//   FramesmithCompanion.exe --write <Framesmith.lua> <AddOns folder> <export folder name> --report <out.txt>

using System;
using System.Collections.Generic;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text;
using System.Text.RegularExpressions;
using System.Windows.Forms;
using Microsoft.Win32;

namespace Framesmith
{
    // ------------------------------------------------------------------
    // Saved data: WoW writes "Name = { ["key"] = value, ... }" Lua tables
    // ------------------------------------------------------------------
    public class LuaReader
    {
        readonly string s;
        int p;
        public LuaReader(string text) { s = text; p = 0; }

        public static Dictionary<string, object> ReadFile(string text)
        {
            var r = new LuaReader(text);
            var top = new Dictionary<string, object>();
            while (true)
            {
                r.Skip();
                if (r.p >= r.s.Length) break;
                var m = Regex.Match(r.s.Substring(r.p, Math.Min(200, r.s.Length - r.p)), @"^([A-Za-z_][A-Za-z0-9_]*)\s*=");
                if (!m.Success) throw new FormatException("Expected Name = at " + r.p);
                r.p += m.Length;
                top[m.Groups[1].Value] = r.Value();
            }
            return top;
        }

        void Skip()
        {
            while (p < s.Length)
            {
                char c = s[p];
                if (char.IsWhiteSpace(c)) { p++; continue; }
                if (c == '-' && p + 1 < s.Length && s[p + 1] == '-')
                {
                    int e = s.IndexOf('\n', p);
                    p = e < 0 ? s.Length : e + 1;
                    continue;
                }
                break;
            }
        }

        object Value()
        {
            Skip();
            if (p >= s.Length) throw new FormatException("Unexpected end");
            char c = s[p];
            if (c == '{') return Table();
            if (c == '"' || c == '\'') return Str();
            if (c == '-' || c == '.' || char.IsDigit(c)) return Number();
            if (Word("true")) return true;
            if (Word("false")) return false;
            if (Word("nil")) return null;
            throw new FormatException("Unexpected '" + c + "' at " + p);
        }

        bool Word(string w)
        {
            if (string.CompareOrdinal(s, p, w, 0, w.Length) != 0) return false;
            int e = p + w.Length;
            if (e < s.Length && (char.IsLetterOrDigit(s[e]) || s[e] == '_')) return false;
            p = e;
            return true;
        }

        object Number()
        {
            var m = Regex.Match(s.Substring(p, Math.Min(64, s.Length - p)), @"^-?(0x[0-9a-fA-F]+|\d*\.?\d+([eE][-+]?\d+)?)");
            if (!m.Success) throw new FormatException("Bad number at " + p);
            p += m.Length;
            string t = m.Value;
            if (t.Contains("0x")) return (double)Convert.ToInt64(t.Replace("0x", ""), 16) * (t.StartsWith("-") ? -1 : 1);
            return double.Parse(t, CultureInfo.InvariantCulture);
        }

        string Str()
        {
            char q = s[p++];
            var sb = new StringBuilder();
            while (true)
            {
                if (p >= s.Length) throw new FormatException("Unfinished text");
                char c = s[p++];
                if (c == q) break;
                if (c != '\\') { sb.Append(c); continue; }
                char n = s[p++];
                switch (n)
                {
                    case 'n': sb.Append('\n'); break;
                    case 't': sb.Append('\t'); break;
                    case 'r': sb.Append('\r'); break;
                    case 'a': sb.Append('\a'); break;
                    case 'b': sb.Append('\b'); break;
                    case 'f': sb.Append('\f'); break;
                    case 'v': sb.Append('\v'); break;
                    case '\\': sb.Append('\\'); break;
                    case '"': sb.Append('"'); break;
                    case '\'': sb.Append('\''); break;
                    case '\n': sb.Append('\n'); break;
                    case '\r': sb.Append('\n'); if (p < s.Length && s[p] == '\n') p++; break;
                    default:
                        if (char.IsDigit(n))
                        {
                            int start = p - 1, len = 1;
                            while (len < 3 && p < s.Length && char.IsDigit(s[p])) { p++; len++; }
                            sb.Append((char)int.Parse(s.Substring(start, len), CultureInfo.InvariantCulture));
                        }
                        else sb.Append(n);
                        break;
                }
            }
            // Lua strings are bytes: WoW writes UTF-8, so turn the bytes back into text
            var raw = sb.ToString();
            var bytes = new byte[raw.Length];
            bool ascii = true;
            for (int i = 0; i < raw.Length; i++) { if (raw[i] > 255) { ascii = false; break; } bytes[i] = (byte)raw[i]; }
            return ascii ? Encoding.UTF8.GetString(bytes) : raw;
        }

        Dictionary<object, object> Table()
        {
            p++;
            var t = new Dictionary<object, object>();
            int n = 0;
            while (true)
            {
                Skip();
                if (p >= s.Length) throw new FormatException("Unfinished table");
                if (s[p] == '}') { p++; break; }
                object key = null;
                if (s[p] == '[')
                {
                    p++;
                    key = Value();
                    Skip();
                    if (s[p] != ']') throw new FormatException("Expected ] at " + p);
                    p++;
                    Skip();
                    if (s[p] != '=') throw new FormatException("Expected = at " + p);
                    p++;
                }
                else
                {
                    var m = Regex.Match(s.Substring(p, Math.Min(200, s.Length - p)), @"^([A-Za-z_][A-Za-z0-9_]*)\s*=(?!=)");
                    if (m.Success) { key = m.Groups[1].Value; p += m.Length; }
                }
                var v = Value();
                if (key == null) { n++; key = (double)n; }
                if (v != null) t[key] = v;
                Skip();
                if (p < s.Length && (s[p] == ',' || s[p] == ';')) p++;
            }
            return t;
        }
    }

    public class Export
    {
        public string Folder, Kind, Project, Version;
        public DateTime At;
        public SortedDictionary<string, string> Files = new SortedDictionary<string, string>();
    }

    public static class Exports
    {
        static readonly Regex SafeFolder = new Regex(@"^[A-Za-z][A-Za-z0-9_]{0,59}$");
        static readonly Regex SafeFile = new Regex(@"^[A-Za-z][A-Za-z0-9_]{0,59}\.(lua|toc)$");

        public static List<Export> Read(string svPath)
        {
            var list = new List<Export>();
            var top = LuaReader.ReadFile(File.ReadAllText(svPath, Encoding.UTF8));
            object dbObj;
            if (!top.TryGetValue("FramesmithDB", out dbObj)) return list;
            var db = dbObj as Dictionary<object, object>;
            object exObj;
            if (db == null || !db.TryGetValue("exports", out exObj)) return list;
            var ex = exObj as Dictionary<object, object>;
            if (ex == null) return list;
            foreach (var kv in ex)
            {
                var e = kv.Value as Dictionary<object, object>;
                if (e == null) continue;
                var x = new Export();
                x.Folder = Get(e, "folder") as string ?? kv.Key as string ?? "";
                x.Kind = Get(e, "kind") as string ?? "lua";
                x.Project = Get(e, "project") as string ?? x.Folder;
                x.Version = Get(e, "version") as string ?? "";
                var at = Get(e, "at");
                x.At = at is double ? new DateTime(1970, 1, 1, 0, 0, 0, DateTimeKind.Utc).AddSeconds((double)at).ToLocalTime() : DateTime.MinValue;
                var files = Get(e, "files") as Dictionary<object, object>;
                if (files != null)
                    foreach (var f in files)
                        if (f.Key is string && f.Value is string) x.Files[(string)f.Key] = (string)f.Value;
                list.Add(x);
            }
            list.Sort((a, b) => b.At.CompareTo(a.At));
            return list;
        }

        static object Get(Dictionary<object, object> t, string k) { object v; return t.TryGetValue(k, out v) ? v : null; }

        public static string Check(Export e)
        {
            if (!SafeFolder.IsMatch(e.Folder ?? "")) return "the folder name \"" + e.Folder + "\" isn't a plain name";
            if (e.Files.Count == 0) return "it has no files";
            foreach (var f in e.Files.Keys) if (!SafeFile.IsMatch(f)) return "the file name \"" + f + "\" isn't allowed";
            return null;
        }

        public static bool MadeByFramesmith(string folder)
        {
            if (!Directory.Exists(folder)) return true;
            var files = Directory.GetFiles(folder);
            if (files.Length == 0) return true;
            foreach (var f in files)
            {
                if (!(f.EndsWith(".lua", StringComparison.OrdinalIgnoreCase) || f.EndsWith(".toc", StringComparison.OrdinalIgnoreCase))) return false;
                if (!File.ReadAllText(f).Contains("Made with Framesmith")) return false;
            }
            return true;
        }

        // Writes the files (old ones kept in a backup folder). Returns what it did.
        public static string Write(Export e, string addOns)
        {
            var bad = Check(e);
            if (bad != null) throw new InvalidOperationException("Not written: " + bad + ".");
            if (string.Equals(e.Folder, "Framesmith", StringComparison.OrdinalIgnoreCase)) throw new InvalidOperationException("Not written: that's Framesmith's own folder.");
            var dir = Path.Combine(addOns, e.Folder);
            string backup = null;
            if (Directory.Exists(dir) && Directory.GetFiles(dir).Length > 0)
            {
                backup = Path.Combine(Path.GetTempPath(), "Framesmith backups", e.Folder + "-" + DateTime.Now.ToString("yyyyMMdd-HHmmss"));
                Directory.CreateDirectory(backup);
                foreach (var f in Directory.GetFiles(dir)) File.Copy(f, Path.Combine(backup, Path.GetFileName(f)), true);
            }
            Directory.CreateDirectory(dir);
            var utf8 = new UTF8Encoding(false);
            foreach (var f in e.Files) File.WriteAllText(Path.Combine(dir, f.Key), f.Value.Replace("\r\n", "\n").Replace("\n", "\r\n"), utf8);
            return "Wrote " + e.Files.Count + " file(s) to " + dir + (backup != null ? " (old files kept in " + backup + ")" : "");
        }
    }

    // ------------------------------------------------------------------
    // Finding the game
    // ------------------------------------------------------------------
    public static class Game
    {
        // The Forever folder (the one with Interface and WTF), or null
        public static string FindRoot()
        {
            // the exe inside an addon: ...\_forever_\Interface\AddOns\Framesmith\companion\bin
            var dir = new DirectoryInfo(AppDomain.CurrentDomain.BaseDirectory);
            for (var d = dir; d != null; d = d.Parent)
                if (Directory.Exists(Path.Combine(d.FullName, "WTF")) && Directory.Exists(Path.Combine(d.FullName, "Interface"))) return d.FullName;
            var tries = new List<string>();
            foreach (var key in new[] { @"SOFTWARE\WOW6432Node\Blizzard Entertainment\World of Warcraft", @"SOFTWARE\Blizzard Entertainment\World of Warcraft" })
            {
                try
                {
                    using (var k = Registry.LocalMachine.OpenSubKey(key))
                    {
                        var path = k == null ? null : k.GetValue("InstallPath") as string;
                        if (!string.IsNullOrEmpty(path))
                        {
                            var parent = Directory.GetParent(path.TrimEnd('\\'));
                            if (parent != null) tries.Add(Path.Combine(parent.FullName, "_forever_"));
                            tries.Add(path);
                        }
                    }
                }
                catch { }
            }
            foreach (var drive in DriveInfo.GetDrives())
            {
                if (drive.DriveType != DriveType.Fixed) continue;
                tries.Add(Path.Combine(drive.Name, @"Program Files (x86)\World of Warcraft\_forever_"));
                tries.Add(Path.Combine(drive.Name, @"Program Files\World of Warcraft\_forever_"));
                tries.Add(Path.Combine(drive.Name, @"World of Warcraft\_forever_"));
                tries.Add(Path.Combine(drive.Name, @"Games\World of Warcraft\_forever_"));
            }
            foreach (var t in tries) if (Directory.Exists(Path.Combine(t, "WTF"))) return t;
            return null;
        }

        // Every account's Framesmith.lua, newest first
        public static List<string> SavedFiles(string root)
        {
            var list = new List<string>();
            var acc = Path.Combine(root ?? "", "WTF", "Account");
            if (!Directory.Exists(acc)) return list;
            foreach (var a in Directory.GetDirectories(acc))
            {
                var f = Path.Combine(a, "SavedVariables", "Framesmith.lua");
                if (File.Exists(f)) list.Add(f);
            }
            list.Sort((x, y) => File.GetLastWriteTime(y).CompareTo(File.GetLastWriteTime(x)));
            return list;
        }
    }

    // ------------------------------------------------------------------
    // The window
    // ------------------------------------------------------------------
    public class MainForm : Form
    {
        readonly TextBox savedBox = new TextBox(), addOnsBox = new TextBox();
        readonly ListView list = new ListView();
        readonly Label status = new Label();
        readonly CheckBox auto = new CheckBox();
        FileSystemWatcher watcher;
        List<Export> exports = new List<Export>();
        readonly HashSet<string> autoWritten = new HashSet<string>();

        public MainForm()
        {
            Text = "Framesmith Companion";
            Width = 820; Height = 520;
            MinimumSize = new Size(640, 360);
            Font = new Font("Segoe UI", 9f);
            BackColor = Color.FromArgb(24, 26, 32);
            ForeColor = Color.FromArgb(230, 230, 235);

            var intro = new Label { Left = 12, Top = 10, Width = 780, Height = 34, ForeColor = Color.FromArgb(255, 209, 0),
                Text = "In game, Export > \"Save for the Windows companion\", then /reload or log out (the game writes saved data then).\nPick one below and Write it into your AddOns folder." };
            Controls.Add(intro);
            AddRow("Saved data", savedBox, 52, BrowseSaved);
            AddRow("AddOns folder", addOnsBox, 82, BrowseAddOns);

            list.Left = 12; list.Top = 116; list.Width = 780; list.Height = 290;
            list.Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right | AnchorStyles.Bottom;
            list.View = View.Details; list.FullRowSelect = true; list.MultiSelect = false; list.HideSelection = false;
            list.BackColor = Color.FromArgb(16, 17, 22); list.ForeColor = ForeColor;
            list.Columns.Add("Folder", 170); list.Columns.Add("Project", 200); list.Columns.Add("What", 90);
            list.Columns.Add("Saved", 140); list.Columns.Add("Files", 160);
            list.DoubleClick += (s, e) => WriteSelected();
            Controls.Add(list);

            int y = 416;
            var write = Button("Write to AddOns", 12, y, 140, (s, e) => WriteSelected());
            Button("Save .lua as...", 160, y, 120, (s, e) => SaveAs());
            Button("Open AddOns folder", 288, y, 140, (s, e) => { if (Directory.Exists(addOnsBox.Text)) System.Diagnostics.Process.Start("explorer.exe", "\"" + addOnsBox.Text + "\""); });
            Button("Refresh", 436, y, 90, (s, e) => Reload());
            auto.Left = 540; auto.Top = y + 4; auto.Width = 260; auto.Text = "Write new exports by themselves";
            auto.Anchor = AnchorStyles.Bottom | AnchorStyles.Left;
            auto.CheckedChanged += (s, e) => { if (auto.Checked) { foreach (var x in exports) autoWritten.Add(Key(x)); } };
            Controls.Add(auto);
            status.Left = 12; status.Top = y + 34; status.Width = 780; status.Height = 20;
            status.Anchor = AnchorStyles.Bottom | AnchorStyles.Left | AnchorStyles.Right;
            Controls.Add(status);
            AcceptButton = write;

            var root = Game.FindRoot();
            var saved = Game.SavedFiles(root);
            savedBox.Text = saved.Count > 0 ? saved[0] : "";
            addOnsBox.Text = root != null ? Path.Combine(root, "Interface", "AddOns") : "";
            if (root == null) status.Text = "Couldn't find World of Warcraft Forever: pick the files with the ... buttons.";
            else if (saved.Count == 0) status.Text = "No Framesmith saved data yet: save an export in game and /reload.";
            Reload();
            Watch();
        }

        static string Key(Export e) { return e.Folder + "|" + e.At.Ticks; }

        void AddRow(string label, TextBox box, int top, EventHandler browse)
        {
            Controls.Add(new Label { Left = 12, Top = top + 3, Width = 100, Text = label });
            box.Left = 116; box.Top = top; box.Width = 630;
            box.Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right;
            box.BackColor = Color.FromArgb(16, 17, 22); box.ForeColor = ForeColor;
            box.Leave += (s, e) => { Reload(); Watch(); };
            Controls.Add(box);
            var b = new Button { Left = 752, Top = top - 1, Width = 40, Height = 24, Text = "...", FlatStyle = FlatStyle.Flat };
            b.Anchor = AnchorStyles.Top | AnchorStyles.Right;
            b.Click += browse;
            Controls.Add(b);
        }

        Button Button(string text, int x, int y, int w, EventHandler click)
        {
            var b = new Button { Left = x, Top = y, Width = w, Height = 28, Text = text, FlatStyle = FlatStyle.Flat };
            b.Anchor = AnchorStyles.Bottom | AnchorStyles.Left;
            b.FlatAppearance.BorderColor = Color.FromArgb(255, 209, 0);
            b.Click += click;
            Controls.Add(b);
            return b;
        }

        void BrowseSaved(object s, EventArgs e)
        {
            using (var d = new OpenFileDialog { Filter = "Framesmith.lua|Framesmith.lua|Lua files|*.lua", Title = "WTF\\Account\\<account>\\SavedVariables\\Framesmith.lua" })
                if (d.ShowDialog(this) == DialogResult.OK) { savedBox.Text = d.FileName; Reload(); Watch(); }
        }

        void BrowseAddOns(object s, EventArgs e)
        {
            using (var d = new FolderBrowserDialog { Description = "The game's Interface\\AddOns folder" })
                if (d.ShowDialog(this) == DialogResult.OK) addOnsBox.Text = d.SelectedPath;
        }

        void Reload()
        {
            list.Items.Clear();
            exports = new List<Export>();
            if (!File.Exists(savedBox.Text)) return;
            try { exports = Exports.Read(savedBox.Text); }
            catch (Exception ex) { status.Text = "Couldn't read the saved data: " + ex.Message; return; }
            foreach (var x in exports)
            {
                var item = new ListViewItem(new[] { x.Folder, x.Project, x.Kind == "addon" ? "Whole addon" : ".lua file",
                    x.At == DateTime.MinValue ? "" : x.At.ToString("yyyy-MM-dd HH:mm"), string.Join(", ", x.Files.Keys.ToArray()) });
                item.Tag = x;
                list.Items.Add(item);
            }
            if (list.Items.Count > 0) list.Items[0].Selected = true;
            status.Text = exports.Count + " export(s) in " + savedBox.Text;
            if (auto.Checked)
                foreach (var x in exports)
                    if (x.Kind == "addon" && autoWritten.Add(Key(x)))
                    {
                        try { status.Text = Exports.Write(x, addOnsBox.Text); }
                        catch (Exception ex) { status.Text = ex.Message; }
                    }
        }

        void Watch()
        {
            if (watcher != null) { watcher.Dispose(); watcher = null; }
            if (!File.Exists(savedBox.Text)) return;
            watcher = new FileSystemWatcher(Path.GetDirectoryName(savedBox.Text), "Framesmith.lua");
            watcher.NotifyFilter = NotifyFilters.LastWrite | NotifyFilters.Size;
            watcher.SynchronizingObject = this;
            watcher.Changed += (s, e) => { System.Threading.Thread.Sleep(300); Reload(); };
            watcher.EnableRaisingEvents = true;
        }

        Export Selected()
        {
            return list.SelectedItems.Count > 0 ? list.SelectedItems[0].Tag as Export : null;
        }

        void WriteSelected()
        {
            var x = Selected();
            if (x == null) return;
            if (!Directory.Exists(addOnsBox.Text)) { status.Text = "Pick the AddOns folder first."; return; }
            if (x.Kind != "addon") { SaveAs(); return; }
            var dir = Path.Combine(addOnsBox.Text, x.Folder);
            if (!Exports.MadeByFramesmith(dir) &&
                MessageBox.Show(this, dir + " already has files Framesmith didn't make. Write over them? (The old files are kept in a backup folder.)",
                    "Framesmith Companion", MessageBoxButtons.YesNo, MessageBoxIcon.Warning) != DialogResult.Yes) return;
            try { status.Text = Exports.Write(x, addOnsBox.Text) + ". /reload in game."; }
            catch (Exception ex) { status.Text = ex.Message; }
        }

        void SaveAs()
        {
            var x = Selected();
            if (x == null) return;
            var lua = x.Files.Keys.FirstOrDefault(k => k.EndsWith(".lua"));
            if (lua == null) return;
            using (var d = new SaveFileDialog { FileName = lua, Filter = "Lua|*.lua" })
                if (d.ShowDialog(this) == DialogResult.OK)
                {
                    File.WriteAllText(d.FileName, x.Files[lua].Replace("\r\n", "\n").Replace("\n", "\r\n"), new UTF8Encoding(false));
                    status.Text = "Saved " + d.FileName;
                }
        }
    }

    public static class Program
    {
        [STAThread]
        public static int Main(string[] args)
        {
            if (args.Length > 0 && args[0].StartsWith("--")) return Cli(args);
            Application.EnableVisualStyles();
            Application.Run(new MainForm());
            return 0;
        }

        static int Cli(string[] args)
        {
            var report = new StringBuilder();
            int code = 0;
            string reportPath = null;
            for (int i = 0; i < args.Length - 1; i++) if (args[i] == "--report") reportPath = args[i + 1];
            try
            {
                if (args[0] == "--list")
                {
                    foreach (var x in Exports.Read(args[1]))
                    {
                        report.AppendLine(x.Folder + "\t" + x.Kind + "\t" + x.Project + "\t" + string.Join(",", x.Files.Keys.ToArray()) + "\t" + (Exports.Check(x) ?? "ok"));
                        foreach (var f in x.Files) report.AppendLine("  " + f.Key + " " + f.Value.Length + " chars");
                    }
                }
                else if (args[0] == "--write")
                {
                    var x = Exports.Read(args[1]).FirstOrDefault(e => e.Folder == args[3]);
                    if (x == null) throw new InvalidOperationException("No export named " + args[3]);
                    report.AppendLine(Exports.Write(x, args[2]));
                }
                else throw new ArgumentException("Unknown option " + args[0]);
            }
            catch (Exception ex) { report.AppendLine("ERROR " + ex.Message); code = 1; }
            if (reportPath != null) File.WriteAllText(reportPath, report.ToString());
            return code;
        }
    }
}
