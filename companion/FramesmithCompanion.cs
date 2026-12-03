// Framesmith by generalwrex. Created 2026-12-02.
// Read the LICENSE file before using any of this code.
// Framesmith Companion (WPF): the Windows side of Framesmith.
//  * Exports: reads Framesmith's saved data (WTF\Account\...\SavedVariables\Framesmith.lua) and
//    writes the addons you saved there ("Save for the Windows companion") into Interface\AddOns.
//  * Watching: watches your exported addons' Design.lua. When one changes (you edited it outside
//    the game), it asks in a corner pop-up and sends it to Framesmith's Inbox.lua; the game reads
//    that at the next /reload and Framesmith asks what to do with it.
// Saved data and designs are read as plain table text: nothing in them runs. Built with Windows'
// own C# compiler (build.ps1), no downloads.
//
//  * Updates: asks GitHub for Framesmith's newest release (no personal info sent), shows a banner
//    when the addon or the companion is older, and can update the companion by itself (the running
//    exe is renamed to .old, the new one put in its place, and .old is deleted at the next start).
//
// Command line (for scripts and tests):
//   FramesmithCompanion.exe --list <Framesmith.lua> --report <out.txt>
//   FramesmithCompanion.exe --write <Framesmith.lua> <AddOns folder> <export folder> --report <out.txt>
//   FramesmithCompanion.exe --send <AddOns folder> <addon folder> --report <out.txt>
//   FramesmithCompanion.exe --version --report <out.txt>
//   FramesmithCompanion.exe --compare <a> <b> --report <out.txt>            (-1, 0 or 1)
//   FramesmithCompanion.exe --release <release.json> [--addon <x.y.z>] [--companion <x.y.z>] --report <out.txt>
//   FramesmithCompanion.exe --url-ok <url> --report <out.txt>
//   FramesmithCompanion.exe --check --report <out.txt>                      (asks GitHub now)
//   FramesmithCompanion.exe --verify <exe> <release.json> --report <out.txt>   (size, SHA-256, --version)
//   FramesmithCompanion.exe --install <new exe> [--target <exe>] --report <out.txt>  (the swap, no restart)
//   FramesmithCompanion.exe --cleanup [--target <exe>] --report <out.txt>   (deletes leftover .old files)

using System;
using System.Collections.Generic;
using System.Collections.ObjectModel;
using System.ComponentModel;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Net;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Markup;
using System.Windows.Threading;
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
            if (t.Contains("0x")) return (double)Convert.ToInt64(t.Replace("-", "").Replace("0x", ""), 16) * (t.StartsWith("-") ? -1 : 1);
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
            return sb.ToString();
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

    public static class Text
    {
        public static readonly UTF8Encoding Utf8 = new UTF8Encoding(false);

        // Files are read as UTF-8 (what the game writes); the Lua reader works on the characters.
        public static string Read(string path) { return File.ReadAllText(path, Utf8); }

        // A Lua string literal (quotes, backslashes, new lines and control characters escaped)
        public static string Quote(string v)
        {
            var sb = new StringBuilder("\"");
            foreach (char c in v)
            {
                if (c == '\\') sb.Append("\\\\");
                else if (c == '"') sb.Append("\\\"");
                else if (c == '\n') sb.Append("\\n");
                else if (c == '\r') sb.Append("\\r");
                else if (c == '\t') sb.Append("\\t");
                else if (c < 32) sb.Append("\\" + ((int)c).ToString("000"));
                else sb.Append(c);
            }
            return sb.Append('"').ToString();
        }

        public static string Hash(string v)
        {
            using (var md5 = MD5.Create())
                return BitConverter.ToString(md5.ComputeHash(Utf8.GetBytes(v))).Replace("-", "");
        }
    }

    // ------------------------------------------------------------------
    // Exports saved in game
    // ------------------------------------------------------------------
    public class Export
    {
        public string Folder { get; set; }
        public string Kind { get; set; }
        public string Project { get; set; }
        public string Version { get; set; }
        public DateTime At { get; set; }
        public SortedDictionary<string, string> Files = new SortedDictionary<string, string>();
        public string What { get { return Kind == "addon" ? "Whole addon" : ".lua file"; } }
        public string Saved { get { return At == DateTime.MinValue ? "" : At.ToString("yyyy-MM-dd HH:mm"); } }
        public string FileList { get { return string.Join(", ", Files.Keys.ToArray()); } }
    }

    public static class Exports
    {
        static readonly Regex SafeFolder = new Regex(@"^[A-Za-z][A-Za-z0-9_]{0,59}$");
        static readonly Regex SafeFile = new Regex(@"^[A-Za-z][A-Za-z0-9_]{0,59}\.(lua|toc)$");

        public static List<Export> Read(string svPath)
        {
            var list = new List<Export>();
            var top = LuaReader.ReadFile(Text.Read(svPath));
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
                if (!Text.Read(f).Contains("Made with Framesmith") && !Text.Read(f).Contains("Framesmith design")) return false;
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
            foreach (var f in e.Files) File.WriteAllText(Path.Combine(dir, f.Key), f.Value.Replace("\r\n", "\n").Replace("\n", "\r\n"), Text.Utf8);
            return "Wrote " + e.Files.Count + " file(s) to " + dir + (backup != null ? " (old files kept in " + backup + ")" : "");
        }
    }

    // ------------------------------------------------------------------
    // Sending changed designs to Framesmith (its Inbox.lua, read by the game at load)
    // ------------------------------------------------------------------
    public static class Inbox
    {
        public class Entry { public string Folder, File, Text; public long At; }

        public static bool IsDesign(string text) { return text.Contains("Framesmith design") || text.Contains("format = \"Framesmith\""); }

        public static string PathFor(string addOns) { return System.IO.Path.Combine(addOns, "Framesmith", "Inbox.lua"); }

        // Entries already in the inbox (the companion keeps one per addon: the newest)
        public static List<Entry> Load(string addOns)
        {
            var list = new List<Entry>();
            var path = PathFor(addOns);
            if (!System.IO.File.Exists(path)) return list;
            try
            {
                var top = LuaReader.ReadFile(Text.Read(path));
                object o;
                if (!top.TryGetValue("FramesmithInbox", out o)) return list;
                var t = o as Dictionary<object, object>;
                if (t == null) return list;
                foreach (var kv in t.OrderBy(k => k.Key is double ? (double)k.Key : 0))
                {
                    var e = kv.Value as Dictionary<object, object>;
                    if (e == null) continue;
                    object f, fi, tx, at;
                    e.TryGetValue("folder", out f); e.TryGetValue("file", out fi); e.TryGetValue("text", out tx); e.TryGetValue("at", out at);
                    if (f is string && tx is string)
                        list.Add(new Entry { Folder = (string)f, File = fi as string ?? "Design.lua", Text = (string)tx, At = at is double ? (long)(double)at : 0 });
                }
            }
            catch { }
            return list;
        }

        public static string Send(string addOns, string folder)
        {
            var design = System.IO.Path.Combine(addOns, folder, "Design.lua");
            if (!System.IO.File.Exists(design)) throw new InvalidOperationException(folder + " has no Design.lua");
            var text = Text.Read(design);
            if (!IsDesign(text)) throw new InvalidOperationException(folder + "\\Design.lua isn't a Framesmith design");
            if (!Directory.Exists(System.IO.Path.Combine(addOns, "Framesmith"))) throw new InvalidOperationException("Framesmith isn't in that AddOns folder");
            var list = Load(addOns).Where(e => e.Folder != folder).ToList();
            list.Add(new Entry { Folder = folder, File = "Design.lua", Text = text, At = (long)(DateTime.UtcNow - new DateTime(1970, 1, 1)).TotalSeconds });
            var sb = new StringBuilder();
            sb.Append("-- Framesmith by generalwrex. Created 2026-12-02.\n");
            sb.Append("-- Read the LICENSE file before using any of this code.\n");
            sb.Append("-- Written by Framesmith Companion: designs you changed outside the game. Framesmith asks about\n");
            sb.Append("-- each one after /reload. The designs are text here; Framesmith reads them, nothing in them runs.\n");
            sb.Append("FramesmithInbox = {\n");
            foreach (var e in list)
                sb.Append("  { folder = " + Text.Quote(e.Folder) + ", file = " + Text.Quote(e.File) + ", at = " + e.At + ",\n    text = " + Text.Quote(e.Text) + " },\n");
            sb.Append("}\n");
            System.IO.File.WriteAllText(PathFor(addOns), sb.ToString(), Text.Utf8);
            return "Sent " + folder + " to Framesmith. /reload in game to load it in.";
        }
    }

    // ------------------------------------------------------------------
    // Finding the game
    // ------------------------------------------------------------------
    public static class Game
    {
        public static string FindRoot()
        {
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
    // Versions and updates (GitHub releases)
    // ------------------------------------------------------------------
    public static class Versions
    {
        // "v1.2.3-beta" -> 1.2.3 with "beta" as the pre-release part
        static void Split(string v, out int[] nums, out string pre)
        {
            v = (v ?? "").Trim();
            if (v.StartsWith("v") || v.StartsWith("V")) v = v.Substring(1);
            pre = "";
            int dash = v.IndexOfAny(new[] { '-', '+', ' ' });
            if (dash >= 0) { pre = v.Substring(dash + 1); v = v.Substring(0, dash); }
            var parts = v.Split('.');
            nums = new int[Math.Max(3, parts.Length)];
            for (int i = 0; i < parts.Length; i++)
            {
                int n;
                var m = Regex.Match(parts[i], @"^\d+");
                nums[i] = m.Success && int.TryParse(m.Value, NumberStyles.None, CultureInfo.InvariantCulture, out n) ? n : 0;
            }
        }

        public static int Compare(string a, string b)
        {
            int[] x, y; string px, py;
            Split(a, out x, out px);
            Split(b, out y, out py);
            for (int i = 0; i < Math.Max(x.Length, y.Length); i++)
            {
                int p = i < x.Length ? x[i] : 0, q = i < y.Length ? y[i] : 0;
                if (p != q) return p < q ? -1 : 1;
            }
            if (px == py) return 0;
            if (px == "") return 1;   // 1.2.0 is newer than 1.2.0-beta
            if (py == "") return -1;
            return Math.Sign(string.CompareOrdinal(px, py));
        }

        public static bool Valid(string v) { return !string.IsNullOrEmpty(v) && Regex.IsMatch(v.Trim(), @"^[vV]?\d+(\.\d+)*"); }

        public static string Clean(string v)
        {
            v = (v ?? "").Trim();
            return v.StartsWith("v") || v.StartsWith("V") ? v.Substring(1) : v;
        }
    }

    public class Release
    {
        public string Tag, Version, Page, Published, AssetName, AssetUrl, AssetDigest;
        public string RepoPath;   // "Owner/Framesmith" from the release page (the repository may have moved)
        public long AssetSize;
        public bool HasCompanion { get { return !string.IsNullOrEmpty(AssetUrl); } }
    }

    public static class Updates
    {
        // Where releases come from. Moving the repository (to an organization, say) = change Owner.
        public const string Owner = "generalwrex";
        public const string Repo = Owner + "/Framesmith";
        public const string Api = "https://api.github.com/repos/" + Repo + "/releases/latest";
        public const string GitHubPage = "https://github.com/" + Repo + "/releases";
        public const string CurseForge = "https://www.curseforge.com/wow/addons/framesmith";
        public const string UserAgent = "Framesmith-Companion";
        public const string AssetName = "Framesmith-Companion.exe";
        // The asset link must be on github.com; its download may hop to these GitHub hosts
        static readonly string[] DownloadHosts = { "github.com", "objects.githubusercontent.com", "release-assets.githubusercontent.com", "github-releases.githubusercontent.com" };

        public static string ExePath { get { return System.Reflection.Assembly.GetExecutingAssembly().Location; } }

        public static Release Parse(string json)
        {
            var ser = new System.Web.Script.Serialization.JavaScriptSerializer();
            var o = ser.DeserializeObject(json) as Dictionary<string, object>;
            if (o == null) throw new FormatException("Not a release");
            var r = new Release();
            r.Tag = Str(o, "tag_name");
            if (!Versions.Valid(r.Tag)) throw new FormatException("The release has no version tag");
            r.Version = Versions.Clean(r.Tag);
            r.Page = Str(o, "html_url");
            r.Published = Str(o, "published_at");
            var pm = Regex.Match(r.Page ?? "", @"^https://github\.com/([A-Za-z0-9-]+/Framesmith)/releases/", RegexOptions.IgnoreCase);
            r.RepoPath = pm.Success ? pm.Groups[1].Value : Repo;
            var assets = Get(o, "assets") as object[];
            if (assets != null)
            {
                Dictionary<string, object> best = null;
                foreach (var a in assets.OfType<Dictionary<string, object>>())
                {
                    var name = Str(a, "name") ?? "";
                    if (!name.EndsWith(".exe", StringComparison.OrdinalIgnoreCase) || name.IndexOf("Companion", StringComparison.OrdinalIgnoreCase) < 0) continue;
                    if (best == null || string.Equals(name, AssetName, StringComparison.OrdinalIgnoreCase)) best = a;
                }
                if (best != null)
                {
                    r.AssetName = Str(best, "name");
                    r.AssetUrl = Str(best, "browser_download_url");
                    r.AssetDigest = Str(best, "digest");
                    var size = Get(best, "size");
                    r.AssetSize = size == null ? 0 : Convert.ToInt64(size, CultureInfo.InvariantCulture);
                }
            }
            return r;
        }

        static object Get(Dictionary<string, object> t, string k) { object v; return t.TryGetValue(k, out v) ? v : null; }
        static string Str(Dictionary<string, object> t, string k) { return Get(t, k) as string; }

        static HttpWebRequest Request(string url)
        {
            ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12;
            var req = (HttpWebRequest)WebRequest.Create(url);
            req.UserAgent = UserAgent;
            req.Timeout = 20000;
            req.ReadWriteTimeout = 60000;
            req.AllowAutoRedirect = false;
            req.Proxy = WebRequest.DefaultWebProxy;
            return req;
        }

        // The newest release, or null with a short reason ("no releases yet", offline...)
        public static Release Fetch(out string why)
        {
            why = null;
            // tests: FRAMESMITH_TEST_RELEASE = a release .json file used instead of asking GitHub
            var fake = Environment.GetEnvironmentVariable("FRAMESMITH_TEST_RELEASE");
            if (!string.IsNullOrEmpty(fake))
            {
                try { return Parse(Text.Read(fake)); }
                catch (Exception ex) { why = "Test release: " + ex.Message; return null; }
            }
            try
            {
                var req = Request(Api);
                req.Accept = "application/vnd.github+json";
                req.AllowAutoRedirect = true;
                using (var res = (HttpWebResponse)req.GetResponse())
                using (var rd = new StreamReader(res.GetResponseStream(), Encoding.UTF8))
                    return Parse(rd.ReadToEnd());
            }
            catch (WebException ex)
            {
                var res = ex.Response as HttpWebResponse;
                if (res == null) why = "Couldn't reach GitHub (offline?).";
                else if (res.StatusCode == HttpStatusCode.NotFound) why = "No releases yet.";
                else if ((int)res.StatusCode == 403 || (int)res.StatusCode == 429) why = "GitHub says to wait a bit before asking again.";
                else why = "GitHub answered " + (int)res.StatusCode + ".";
            }
            catch (Exception ex) { why = "Couldn't read GitHub's answer: " + ex.Message; }
            return null;
        }

        public static bool HostOk(Uri u)
        {
            return u.Scheme == Uri.UriSchemeHttps && u.IsDefaultPort && DownloadHosts.Contains(u.Host.ToLowerInvariant());
        }

        // The link GitHub gives must be a Framesmith release download on github.com: this repository,
        // or where GitHub says it moved to (repoPath from the release page; GitHub redirects the API)
        public static bool AssetUrlOk(string url, string repoPath = null)
        {
            Uri u;
            if (!Uri.TryCreate(url, UriKind.Absolute, out u)) return false;
            if (u.Scheme != Uri.UriSchemeHttps || !u.IsDefaultPort || u.Host.ToLowerInvariant() != "github.com") return false;
            foreach (var repo in new[] { Repo, repoPath })
                if (!string.IsNullOrEmpty(repo) && u.AbsolutePath.StartsWith("/" + repo + "/releases/download/", StringComparison.OrdinalIgnoreCase)) return true;
            return false;
        }

        public static string AddonVersion(string addOns)
        {
            try
            {
                var toc = Path.Combine(addOns ?? "", "Framesmith", "Framesmith.toc");
                if (!File.Exists(toc)) return null;
                foreach (var line in File.ReadAllLines(toc))
                {
                    var m = Regex.Match(line, @"^##\s*Version\s*:\s*(\S+)");
                    if (m.Success) return m.Groups[1].Value;
                }
            }
            catch { }
            return null;
        }

        // Downloads the companion from the release next to the running exe and checks it. Returns the file.
        public static string Download(Release r, string exe)
        {
            if (!r.HasCompanion) throw new InvalidOperationException("This release has no companion download.");
            if (!AssetUrlOk(r.AssetUrl, r.RepoPath)) throw new InvalidOperationException("The download link isn't a Framesmith release on github.com.");
            var dest = exe + ".new";
            var url = new Uri(r.AssetUrl);
            for (int hop = 0; ; hop++)
            {
                if (hop > 5) throw new InvalidOperationException("Too many redirects.");
                if (!HostOk(url)) throw new InvalidOperationException("The download went to " + url.Host + ", not GitHub.");
                var req = Request(url.AbsoluteUri);
                req.Accept = "application/octet-stream";
                using (var res = (HttpWebResponse)req.GetResponse())
                {
                    int code = (int)res.StatusCode;
                    if (code >= 300 && code < 400)
                    {
                        var loc = res.Headers["Location"];
                        if (string.IsNullOrEmpty(loc)) throw new InvalidOperationException("A redirect with nowhere to go.");
                        url = new Uri(url, loc);
                        continue;
                    }
                    if (code != 200) throw new InvalidOperationException("The download answered " + code + ".");
                    using (var s = res.GetResponseStream())
                    using (var f = File.Create(dest))
                    {
                        var buf = new byte[81920];
                        long total = 0;
                        int n;
                        while ((n = s.Read(buf, 0, buf.Length)) > 0)
                        {
                            total += n;
                            if (total > 50L * 1024 * 1024) throw new InvalidOperationException("The download is far too big.");
                            f.Write(buf, 0, n);
                        }
                    }
                    break;
                }
            }
            var bad = Verify(dest, r);
            if (bad != null) { try { File.Delete(dest); } catch { } throw new InvalidOperationException("The download didn't check out: " + bad); }
            return dest;
        }

        // null when the file looks right: a Windows program, the size and SHA-256 GitHub lists, and it
        // says the release's version when asked (--version)
        public static string Verify(string file, Release r)
        {
            var bytes = File.ReadAllBytes(file);
            if (bytes.Length < 2 || bytes[0] != 'M' || bytes[1] != 'Z') return "not a Windows program";
            if (r.AssetSize > 0 && bytes.Length != r.AssetSize) return "size " + bytes.Length + ", expected " + r.AssetSize;
            if (!string.IsNullOrEmpty(r.AssetDigest) && r.AssetDigest.StartsWith("sha256:", StringComparison.OrdinalIgnoreCase))
            {
                using (var sha = SHA256.Create())
                {
                    var hex = BitConverter.ToString(sha.ComputeHash(bytes)).Replace("-", "").ToLowerInvariant();
                    if (hex != r.AssetDigest.Substring(7).ToLowerInvariant()) return "SHA-256 doesn't match";
                }
            }
            var said = AskVersion(file);
            if (said == null) return "it didn't answer --version";
            if (Versions.Compare(said, r.Version) != 0) return "it says it's " + said + ", the release is " + r.Version;
            return null;
        }

        public static string AskVersion(string exe)
        {
            var report = Path.Combine(Path.GetTempPath(), "framesmith-companion-version-" + Guid.NewGuid().ToString("N") + ".txt");
            try
            {
                var psi = new System.Diagnostics.ProcessStartInfo(exe, "--version --report \"" + report + "\"") { UseShellExecute = false, CreateNoWindow = true };
                using (var p = System.Diagnostics.Process.Start(psi))
                {
                    if (!p.WaitForExit(20000)) { try { p.Kill(); } catch { } return null; }
                    if (p.ExitCode != 0 || !File.Exists(report)) return null;
                }
                return File.ReadAllText(report).Trim();
            }
            catch { return null; }
            finally { try { File.Delete(report); } catch { } }
        }

        // Swaps the new exe in. The running one can't be deleted but can be renamed, so it becomes .old.
        public static void Install(string newFile, string exe)
        {
            var old = exe + ".old";
            if (File.Exists(old))
            {
                try { File.Delete(old); }
                catch { old = exe + "." + DateTime.Now.ToString("yyyyMMddHHmmss") + ".old"; }
            }
            File.Move(exe, old);
            try { File.Move(newFile, exe); }
            catch { File.Move(old, exe); throw; }
        }

        // Deletes .old copies left by an update (and a half-done .new). Returns how many went.
        public static int Cleanup(string exe)
        {
            int n = 0;
            var dir = Path.GetDirectoryName(exe);
            var name = Path.GetFileName(exe);
            foreach (var f in Directory.GetFiles(dir, name + "*.old").Concat(Directory.GetFiles(dir, name + ".new")))
            {
                try { File.Delete(f); n++; } catch { }
            }
            return n;
        }
    }

    // ------------------------------------------------------------------
    // Settings (a small text file in %APPDATA%\Framesmith Companion)
    // ------------------------------------------------------------------
    public static class Prefs
    {
        static readonly string Dir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Framesmith Companion");
        static readonly string FilePath = Path.Combine(Dir, "settings.txt");
        static Dictionary<string, string> values;

        static Dictionary<string, string> All()
        {
            if (values != null) return values;
            values = new Dictionary<string, string>();
            try
            {
                if (File.Exists(FilePath))
                    foreach (var line in File.ReadAllLines(FilePath))
                    {
                        int i = line.IndexOf('=');
                        if (i > 0) values[line.Substring(0, i)] = line.Substring(i + 1);
                    }
            }
            catch { }
            return values;
        }

        public static string Get(string k, string d) { string v; return All().TryGetValue(k, out v) ? v : d; }
        public static bool On(string k, bool d) { return Get(k, d ? "1" : "0") == "1"; }
        public static void Set(string k, string v)
        {
            All()[k] = v;
            try
            {
                Directory.CreateDirectory(Dir);
                File.WriteAllLines(FilePath, values.Select(kv => kv.Key + "=" + kv.Value).ToArray());
            }
            catch { }
        }
        public static void Set(string k, bool v) { Set(k, v ? "1" : "0"); }
        public static HashSet<string> Set(string k) { return new HashSet<string>(Get(k, "").Split(new[] { ';' }, StringSplitOptions.RemoveEmptyEntries)); }
        public static void SetSet(string k, HashSet<string> s) { Set(k, string.Join(";", s.ToArray())); }
    }

    // A watched addon (a row on the Watching tab)
    public class Watched : INotifyPropertyChanged
    {
        string changed = "", sent = "";
        bool always;
        public string Folder { get; set; }
        public string Changed { get { return changed; } set { changed = value; Notify("Changed"); } }
        public string Sent { get { return sent; } set { sent = value; Notify("Sent"); } }
        public bool Always { get { return always; } set { always = value; Notify("Always"); Notify("AlwaysText"); } }
        public string AlwaysText { get { return always ? "Always send" : "Ask"; } }
        public event PropertyChangedEventHandler PropertyChanged;
        void Notify(string p) { var h = PropertyChanged; if (h != null) h(this, new PropertyChangedEventArgs(p)); }
    }

    // ------------------------------------------------------------------
    // The window (XAML in code: no build step beyond csc)
    // ------------------------------------------------------------------
    public static class Ui
    {
        public const string Styles = @"
<ResourceDictionary xmlns='http://schemas.microsoft.com/winfx/2006/xaml/presentation' xmlns:x='http://schemas.microsoft.com/winfx/2006/xaml'>
  <SolidColorBrush x:Key='Bg' Color='#15171C'/>
  <SolidColorBrush x:Key='Panel' Color='#1D2027'/>
  <SolidColorBrush x:Key='Edge' Color='#2E323C'/>
  <SolidColorBrush x:Key='Gold' Color='#FFD100'/>
  <SolidColorBrush x:Key='TextBrush' Color='#E6E6EB'/>
  <SolidColorBrush x:Key='Dim' Color='#8A8F9C'/>
  <Style TargetType='TextBox'>
    <Setter Property='Background' Value='#101216'/><Setter Property='Foreground' Value='{StaticResource TextBrush}'/>
    <Setter Property='BorderBrush' Value='{StaticResource Edge}'/><Setter Property='Padding' Value='6,4'/><Setter Property='CaretBrush' Value='#FFD100'/>
  </Style>
  <Style TargetType='Button'>
    <Setter Property='Foreground' Value='{StaticResource TextBrush}'/><Setter Property='Background' Value='#262A33'/>
    <Setter Property='Padding' Value='14,6'/><Setter Property='Margin' Value='0,0,8,0'/><Setter Property='Cursor' Value='Hand'/>
    <Setter Property='Template'><Setter.Value>
      <ControlTemplate TargetType='Button'>
        <Border x:Name='b' Background='{TemplateBinding Background}' BorderBrush='#3A3F4B' BorderThickness='1' CornerRadius='4' Padding='{TemplateBinding Padding}'>
          <ContentPresenter HorizontalAlignment='Center' VerticalAlignment='Center'/>
        </Border>
        <ControlTemplate.Triggers>
          <Trigger Property='IsMouseOver' Value='True'><Setter TargetName='b' Property='BorderBrush' Value='#FFD100'/><Setter TargetName='b' Property='Background' Value='#30343E'/></Trigger>
          <Trigger Property='IsPressed' Value='True'><Setter TargetName='b' Property='Background' Value='#1A1C22'/></Trigger>
          <Trigger Property='IsEnabled' Value='False'><Setter Property='Opacity' Value='0.45'/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate>
    </Setter.Value></Setter>
  </Style>
  <Style x:Key='Main' TargetType='Button' BasedOn='{StaticResource {x:Type Button}}'>
    <Setter Property='Background' Value='#5A4300'/><Setter Property='Foreground' Value='#FFE680'/>
  </Style>
  <Style TargetType='CheckBox'><Setter Property='Foreground' Value='{StaticResource TextBrush}'/><Setter Property='VerticalContentAlignment' Value='Center'/></Style>
  <Style TargetType='ListView'>
    <Setter Property='Background' Value='#101216'/><Setter Property='Foreground' Value='{StaticResource TextBrush}'/><Setter Property='BorderBrush' Value='{StaticResource Edge}'/>
  </Style>
  <Style TargetType='GridViewColumnHeader'>
    <Setter Property='Background' Value='#1D2027'/><Setter Property='Foreground' Value='#FFD100'/><Setter Property='BorderBrush' Value='#2E323C'/>
    <Setter Property='Padding' Value='8,5'/><Setter Property='HorizontalContentAlignment' Value='Left'/>
    <Setter Property='Template'><Setter.Value>
      <ControlTemplate TargetType='GridViewColumnHeader'>
        <Border Background='{TemplateBinding Background}' BorderBrush='{TemplateBinding BorderBrush}' BorderThickness='0,0,1,1' Padding='{TemplateBinding Padding}'>
          <ContentPresenter HorizontalAlignment='Left' TextElement.Foreground='#FFD100'/>
        </Border>
      </ControlTemplate>
    </Setter.Value></Setter>
  </Style>
  <Style TargetType='ListViewItem'>
    <Setter Property='Padding' Value='4,5'/>
    <Setter Property='Template'><Setter.Value>
      <ControlTemplate TargetType='ListViewItem'>
        <Border x:Name='r' Background='Transparent' Padding='{TemplateBinding Padding}' BorderThickness='2,0,0,0' BorderBrush='Transparent'>
          <GridViewRowPresenter/>
        </Border>
        <ControlTemplate.Triggers>
          <Trigger Property='IsMouseOver' Value='True'><Setter TargetName='r' Property='Background' Value='#1F232B'/></Trigger>
          <Trigger Property='IsSelected' Value='True'><Setter TargetName='r' Property='Background' Value='#2A2614'/><Setter TargetName='r' Property='BorderBrush' Value='#FFD100'/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate>
    </Setter.Value></Setter>
  </Style>
  <Style TargetType='TabItem'>
    <Setter Property='Foreground' Value='#B8BCC6'/>
    <Setter Property='Template'><Setter.Value>
      <ControlTemplate TargetType='TabItem'>
        <Border x:Name='t' Padding='18,8' Margin='0,0,4,0' Background='Transparent' BorderThickness='0,0,0,2' BorderBrush='Transparent'>
          <ContentPresenter ContentSource='Header'/>
        </Border>
        <ControlTemplate.Triggers>
          <Trigger Property='IsSelected' Value='True'><Setter TargetName='t' Property='BorderBrush' Value='#FFD100'/><Setter Property='Foreground' Value='#FFD100'/></Trigger>
          <Trigger Property='IsMouseOver' Value='True'><Setter Property='Foreground' Value='#FFFFFF'/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate>
    </Setter.Value></Setter>
  </Style>
</ResourceDictionary>";

        public const string MainXaml = @"
<Window xmlns='http://schemas.microsoft.com/winfx/2006/xaml/presentation' xmlns:x='http://schemas.microsoft.com/winfx/2006/xaml'
        Title='Framesmith Companion' Width='940' Height='620' MinWidth='720' MinHeight='460' Background='#15171C' Foreground='#E6E6EB' FontFamily='Segoe UI' FontSize='13'>
  <DockPanel Margin='18'>
    <StackPanel DockPanel.Dock='Top' Margin='0,0,0,12'>
      <TextBlock Text='Framesmith Companion' FontSize='22' FontWeight='SemiBold' Foreground='#FFD100'/>
      <TextBlock Text='Writes the addons you export in game, and sends designs you change outside the game back to Framesmith.' Foreground='#8A8F9C' Margin='0,2,0,0'/>
    </StackPanel>
    <Border x:Name='Banner' DockPanel.Dock='Top' Visibility='Collapsed' Margin='0,0,0,12' Padding='14,10' Background='#FFD100' CornerRadius='5'>
      <DockPanel>
        <StackPanel DockPanel.Dock='Right' Orientation='Horizontal' VerticalAlignment='Center'>
          <StackPanel.Resources>
            <Style TargetType='Button' BasedOn='{StaticResource {x:Type Button}}'>
              <Setter Property='Background' Value='#15171C'/><Setter Property='Foreground' Value='#FFD100'/><Setter Property='Padding' Value='12,5'/>
            </Style>
          </StackPanel.Resources>
          <Button x:Name='BannerCF' Content='Open CurseForge'/>
          <Button x:Name='BannerUpdate' Content='Update the companion'/>
          <Button x:Name='BannerRestart' Content='Restart now'/>
          <Button x:Name='BannerHide' Content='Later' Margin='0'/>
        </StackPanel>
        <TextBlock x:Name='BannerText' Foreground='#15171C' FontWeight='SemiBold' TextWrapping='Wrap' VerticalAlignment='Center' Margin='0,0,12,0'/>
      </DockPanel>
    </Border>
    <Border DockPanel.Dock='Bottom' Margin='0,12,0,0' Padding='10,6' Background='#1D2027' CornerRadius='4'>
      <TextBlock x:Name='Status' Foreground='#B8BCC6' TextTrimming='CharacterEllipsis'/>
    </Border>
    <TabControl Background='Transparent' BorderThickness='0' Padding='0,10,0,0'>
      <TabItem Header='Exports'>
        <DockPanel>
          <Grid DockPanel.Dock='Top' Margin='0,0,0,10'>
            <Grid.ColumnDefinitions><ColumnDefinition Width='110'/><ColumnDefinition/><ColumnDefinition Width='Auto'/></Grid.ColumnDefinitions>
            <Grid.RowDefinitions><RowDefinition/><RowDefinition/></Grid.RowDefinitions>
            <TextBlock Text='Saved data' VerticalAlignment='Center' Foreground='#8A8F9C'/>
            <TextBox x:Name='SavedBox' Grid.Column='1' Margin='0,0,8,6'/>
            <Button x:Name='BrowseSaved' Grid.Column='2' Content='Browse' Margin='0,0,0,6'/>
            <TextBlock Grid.Row='1' Text='AddOns folder' VerticalAlignment='Center' Foreground='#8A8F9C'/>
            <TextBox x:Name='AddOnsBox' Grid.Row='1' Grid.Column='1' Margin='0,0,8,0'/>
            <Button x:Name='BrowseAddOns' Grid.Row='1' Grid.Column='2' Content='Browse' Margin='0'/>
          </Grid>
          <TextBlock DockPanel.Dock='Top' Foreground='#8A8F9C' TextWrapping='Wrap' Margin='0,0,0,8'
            Text='In game: Export, Save for the Windows companion, then /reload (the game writes saved data then). Pick one and Write it into your AddOns folder.'/>
          <StackPanel DockPanel.Dock='Bottom' Orientation='Horizontal' Margin='0,10,0,0'>
            <Button x:Name='WriteBtn' Content='Write to AddOns' Style='{StaticResource Main}'/>
            <Button x:Name='SaveAsBtn' Content='Save .lua as...'/>
            <Button x:Name='OpenBtn' Content='Open AddOns folder'/>
            <Button x:Name='RefreshBtn' Content='Refresh'/>
            <CheckBox x:Name='AutoWrite' Content='Write new exports by themselves' Margin='8,0,0,0'/>
          </StackPanel>
          <ListView x:Name='ExportList'>
            <ListView.View><GridView>
              <GridViewColumn Header='Folder' Width='170' DisplayMemberBinding='{Binding Folder}'/>
              <GridViewColumn Header='Project' Width='200' DisplayMemberBinding='{Binding Project}'/>
              <GridViewColumn Header='What' Width='100' DisplayMemberBinding='{Binding What}'/>
              <GridViewColumn Header='Saved' Width='140' DisplayMemberBinding='{Binding Saved}'/>
              <GridViewColumn Header='Files' Width='260' DisplayMemberBinding='{Binding FileList}'/>
            </GridView></ListView.View>
          </ListView>
        </DockPanel>
      </TabItem>
      <TabItem Header='Watching'>
        <DockPanel>
          <StackPanel DockPanel.Dock='Top' Margin='0,0,0,10'>
            <CheckBox x:Name='WatchBox' Content='Watch my exported addons for changes (their Design.lua)'/>
            <CheckBox x:Name='TrayBox' Content='Keep watching from the tray when I close this window' Margin='0,6,0,0'/>
            <TextBlock Foreground='#8A8F9C' TextWrapping='Wrap' Margin='0,8,0,0'
              Text='Edit an addon&apos;s Design.lua outside the game and this asks whether to send it to Framesmith. After /reload, Framesmith asks what to do with it: update the project, open it as a new one, look at it first, or ignore it.'/>
          </StackPanel>
          <StackPanel DockPanel.Dock='Bottom' Orientation='Horizontal' Margin='0,10,0,0'>
            <Button x:Name='SendBtn' Content='Send to Framesmith now' Style='{StaticResource Main}'/>
            <Button x:Name='AlwaysBtn' Content='Always send / Ask'/>
            <Button x:Name='OpenFileBtn' Content='Open Design.lua'/>
            <Button x:Name='RescanBtn' Content='Look again'/>
          </StackPanel>
          <ListView x:Name='WatchList'>
            <ListView.View><GridView>
              <GridViewColumn Header='Addon' Width='200' DisplayMemberBinding='{Binding Folder}'/>
              <GridViewColumn Header='Design.lua changed' Width='180' DisplayMemberBinding='{Binding Changed}'/>
              <GridViewColumn Header='Sent to Framesmith' Width='180' DisplayMemberBinding='{Binding Sent}'/>
              <GridViewColumn Header='When it changes' Width='140' DisplayMemberBinding='{Binding AlwaysText}'/>
            </GridView></ListView.View>
          </ListView>
        </DockPanel>
      </TabItem>
      <TabItem x:Name='AboutTab' Header='About'>
        <ScrollViewer VerticalScrollBarVisibility='Auto'>
          <StackPanel MaxWidth='720' HorizontalAlignment='Left'>
            <Border Background='#1D2027' BorderBrush='#2E323C' BorderThickness='1' CornerRadius='5' Padding='16,12'>
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width='190'/><ColumnDefinition/></Grid.ColumnDefinitions>
                <Grid.RowDefinitions><RowDefinition/><RowDefinition/><RowDefinition/><RowDefinition/></Grid.RowDefinitions>
                <TextBlock Text='Framesmith Companion' Foreground='#8A8F9C' Margin='0,3'/>
                <TextBlock x:Name='VerCompanion' Grid.Column='1' Margin='0,3'/>
                <TextBlock Grid.Row='1' Text='Framesmith addon (installed)' Foreground='#8A8F9C' Margin='0,3'/>
                <TextBlock x:Name='VerAddon' Grid.Row='1' Grid.Column='1' Margin='0,3'/>
                <TextBlock Grid.Row='2' Text='Newest release' Foreground='#8A8F9C' Margin='0,3'/>
                <TextBlock x:Name='VerLatest' Grid.Row='2' Grid.Column='1' Margin='0,3' TextWrapping='Wrap'/>
                <TextBlock Grid.Row='3' Text='Last checked' Foreground='#8A8F9C' Margin='0,3'/>
                <TextBlock x:Name='VerChecked' Grid.Row='3' Grid.Column='1' Margin='0,3'/>
              </Grid>
            </Border>
            <WrapPanel Margin='0,12,0,0'>
              <Button x:Name='CheckNow' Content='Check now' Style='{StaticResource Main}' Margin='0,0,8,8'/>
              <Button x:Name='UpdateNow' Content='Update the companion' Margin='0,0,8,8'/>
              <Button x:Name='OpenCF' Content='Framesmith on CurseForge' Margin='0,0,8,8'/>
              <Button x:Name='OpenGH' Content='Releases on GitHub' Margin='0,0,8,8'/>
            </WrapPanel>
            <CheckBox x:Name='CheckUpdatesBox' Content='Check for updates (when it starts, then every 6 hours)' Margin='0,6,0,0'/>
            <CheckBox x:Name='SelfUpdateBox' Content='Update the companion by itself' Margin='0,8,0,0'/>
            <TextBlock Foreground='#8A8F9C' TextWrapping='Wrap' Margin='0,10,0,0'
              Text='Checking asks GitHub for the newest Framesmith release. Nothing about you or your PC is sent. The addon updates through CurseForge (or your addon app); the companion can replace itself: the new copy is downloaded from GitHub, checked, and used the next time it starts (straight away from the tray).'/>
            <TextBlock Foreground='#5E6370' Margin='0,14,0,0' Text='Framesmith by generalwrex. MIT license.'/>
          </StackPanel>
        </ScrollViewer>
      </TabItem>
    </TabControl>
  </DockPanel>
</Window>";

        public const string ToastXaml = @"
<Window xmlns='http://schemas.microsoft.com/winfx/2006/xaml/presentation' xmlns:x='http://schemas.microsoft.com/winfx/2006/xaml'
        Width='420' SizeToContent='Height' WindowStyle='None' AllowsTransparency='True' Background='Transparent'
        Topmost='True' ShowInTaskbar='False' ResizeMode='NoResize' FontFamily='Segoe UI' FontSize='13'>
  <Border Background='#1D2027' BorderBrush='#FFD100' BorderThickness='1' CornerRadius='6' Padding='16' Margin='8'>
    <StackPanel>
      <TextBlock Text='Framesmith Companion' Foreground='#FFD100' FontWeight='SemiBold'/>
      <TextBlock x:Name='Msg' Foreground='#E6E6EB' TextWrapping='Wrap' Margin='0,6,0,12'/>
      <WrapPanel>
        <Button x:Name='Send' Content='Send to Framesmith' Style='{StaticResource Main}' Margin='0,0,8,8'/>
        <Button x:Name='Always' Content='Always for this addon' Margin='0,0,8,8'/>
        <Button x:Name='Look' Content='Open the file' Margin='0,0,8,8'/>
        <Button x:Name='Ignore' Content='Ignore' Margin='0,0,8,8'/>
      </WrapPanel>
    </StackPanel>
  </Border>
</Window>";
    }

    public class Companion
    {
        Window win;
        TextBlock status;
        TextBox savedBox, addOnsBox;
        ListView exportList, watchList;
        CheckBox autoWrite, watchBox, trayBox;
        readonly ObservableCollection<Watched> watched = new ObservableCollection<Watched>();
        FileSystemWatcher savedWatcher, designWatcher;
        readonly Dictionary<string, DispatcherTimer> pending = new Dictionary<string, DispatcherTimer>();
        readonly Dictionary<string, string> lastHash = new Dictionary<string, string>();
        readonly HashSet<string> autoWritten = new HashSet<string>();
        System.Windows.Forms.NotifyIcon tray;
        bool quitting;
        // updates
        Release latest;
        string latestWhy, readyVersion;
        DateTime lastCheck;
        bool checking, updating;
        DispatcherTimer checkTimer;
        CheckBox checkUpdatesBox, selfUpdateBox;

        T Find<T>(string name) where T : class { return win.FindName(name) as T; }

        public void Run(string[] args)
        {
            bool startHidden = args.Contains("--tray");
            int u = Array.IndexOf(args, "--updated");
            string updatedFrom = u >= 0 && u + 1 < args.Length ? args[u + 1] : null;
            var app = new Application();
            app.ShutdownMode = ShutdownMode.OnExplicitShutdown;
            app.Resources.MergedDictionaries.Add((ResourceDictionary)XamlReader.Parse(Ui.Styles));
            win = (Window)XamlReader.Parse(Ui.MainXaml);
            status = Find<TextBlock>("Status");
            savedBox = Find<TextBox>("SavedBox");
            addOnsBox = Find<TextBox>("AddOnsBox");
            exportList = Find<ListView>("ExportList");
            watchList = Find<ListView>("WatchList");
            autoWrite = Find<CheckBox>("AutoWrite");
            watchBox = Find<CheckBox>("WatchBox");
            trayBox = Find<CheckBox>("TrayBox");
            watchList.ItemsSource = watched;

            Find<Button>("BrowseSaved").Click += (s, e) => BrowseSaved();
            Find<Button>("BrowseAddOns").Click += (s, e) => BrowseAddOns();
            Find<Button>("WriteBtn").Click += (s, e) => WriteSelected();
            Find<Button>("SaveAsBtn").Click += (s, e) => SaveAs();
            Find<Button>("OpenBtn").Click += (s, e) => { if (Directory.Exists(addOnsBox.Text)) System.Diagnostics.Process.Start("explorer.exe", "\"" + addOnsBox.Text + "\""); };
            Find<Button>("RefreshBtn").Click += (s, e) => ReloadExports();
            Find<Button>("SendBtn").Click += (s, e) => { var w = watchList.SelectedItem as Watched; if (w != null) SendDesign(w.Folder); };
            Find<Button>("AlwaysBtn").Click += (s, e) => { var w = watchList.SelectedItem as Watched; if (w != null) SetAlways(w.Folder, !w.Always); };
            Find<Button>("OpenFileBtn").Click += (s, e) => { var w = watchList.SelectedItem as Watched; if (w != null) OpenDesign(w.Folder); };
            Find<Button>("RescanBtn").Click += (s, e) => ScanDesigns();
            exportList.MouseDoubleClick += (s, e) => WriteSelected();
            savedBox.LostFocus += (s, e) => { Prefs.Set("saved", savedBox.Text); ReloadExports(); WatchSaved(); };
            addOnsBox.LostFocus += (s, e) => { Prefs.Set("addons", addOnsBox.Text); ScanDesigns(); WatchDesigns(); };
            autoWrite.IsChecked = Prefs.On("autoWrite", false);
            autoWrite.Checked += (s, e) => { Prefs.Set("autoWrite", true); foreach (Export x in exportList.Items) autoWritten.Add(x.Folder + "|" + x.At.Ticks); };
            autoWrite.Unchecked += (s, e) => Prefs.Set("autoWrite", false);
            watchBox.IsChecked = Prefs.On("watch", true);
            watchBox.Checked += (s, e) => { Prefs.Set("watch", true); WatchDesigns(); };
            watchBox.Unchecked += (s, e) => { Prefs.Set("watch", false); WatchDesigns(); };
            trayBox.IsChecked = Prefs.On("tray", true);
            trayBox.Checked += (s, e) => Prefs.Set("tray", true);
            trayBox.Unchecked += (s, e) => Prefs.Set("tray", false);

            var root = Game.FindRoot();
            var saved = Game.SavedFiles(root);
            savedBox.Text = Prefs.Get("saved", saved.Count > 0 ? saved[0] : "");
            if (!File.Exists(savedBox.Text) && saved.Count > 0) savedBox.Text = saved[0];
            addOnsBox.Text = Prefs.Get("addons", root != null ? Path.Combine(root, "Interface", "AddOns") : "");
            if (!Directory.Exists(addOnsBox.Text) && root != null) addOnsBox.Text = Path.Combine(root, "Interface", "AddOns");
            if (root == null) Say("Couldn't find World of Warcraft Forever: pick the files with Browse.");
            ReloadExports();
            ScanDesigns();
            WatchSaved();
            WatchDesigns();
            MakeTray();
            SetupUpdates();
            if (updatedFrom != null) Say("Updated the companion from " + updatedFrom + " to " + Build.Version + ".");

            win.Closing += (s, e) =>
            {
                if (!quitting && trayBox.IsChecked == true && watchBox.IsChecked == true)
                {
                    e.Cancel = true;
                    win.Hide();
                    tray.ShowBalloonTip(3000, "Framesmith Companion", "Still watching your designs. Right-click the tray icon to quit.", System.Windows.Forms.ToolTipIcon.Info);
                }
            };
            win.Closed += (s, e) => Quit();
            var shot = Environment.GetEnvironmentVariable("FRAMESMITH_SHOT");
            if (!string.IsNullOrEmpty(shot)) Shot(shot, Environment.GetEnvironmentVariable("FRAMESMITH_SHOT_TAB"));
            else if (!startHidden) win.Show();
            app.Run();
        }

        // tests: FRAMESMITH_SHOT = a .png path. The window opens off-screen without taking focus, is
        // drawn into that picture once the update check has run, and the companion quits.
        void Shot(string png, string tab)
        {
            if (tray != null) tray.Visible = false;
            win.ShowActivated = false;
            win.ShowInTaskbar = false;
            win.WindowStartupLocation = WindowStartupLocation.Manual;
            win.Left = -20000; win.Top = -20000;
            if (!string.IsNullOrEmpty(tab))
                foreach (var t in FindAll<TabItem>(win)) if ((t.Header as string) == tab) t.IsSelected = true;
            win.Show();
            Later("shot", 4000, () =>
            {
                var root = (FrameworkElement)win.Content;
                var dpi = System.Windows.Media.VisualTreeHelper.GetDpi(win);
                var rtb = new System.Windows.Media.Imaging.RenderTargetBitmap((int)(win.ActualWidth * dpi.DpiScaleX), (int)(win.ActualHeight * dpi.DpiScaleY), dpi.PixelsPerInchX, dpi.PixelsPerInchY, System.Windows.Media.PixelFormats.Pbgra32);
                var dv = new System.Windows.Media.DrawingVisual();
                using (var dc = dv.RenderOpen())
                {
                    dc.DrawRectangle(win.Background, null, new Rect(0, 0, win.ActualWidth, win.ActualHeight));
                    dc.DrawRectangle(new System.Windows.Media.VisualBrush(root), null, new Rect(root.TranslatePoint(new Point(0, 0), win), new Size(root.ActualWidth, root.ActualHeight)));
                }
                rtb.Render(dv);
                var enc = new System.Windows.Media.Imaging.PngBitmapEncoder();
                enc.Frames.Add(System.Windows.Media.Imaging.BitmapFrame.Create(rtb));
                using (var f = File.Create(png)) enc.Save(f);
                quitting = true;
                win.Close();
            });
        }

        static IEnumerable<T> FindAll<T>(DependencyObject o) where T : DependencyObject
        {
            foreach (var c in LogicalTreeHelper.GetChildren(o).OfType<DependencyObject>())
            {
                if (c is T) yield return (T)c;
                foreach (var d in FindAll<T>(c)) yield return d;
            }
        }

        // ---------------- Updates ----------------
        void SetupUpdates()
        {
            checkUpdatesBox = Find<CheckBox>("CheckUpdatesBox");
            selfUpdateBox = Find<CheckBox>("SelfUpdateBox");
            checkUpdatesBox.IsChecked = Prefs.On("checkUpdates", true);
            checkUpdatesBox.Checked += (s, e) => { Prefs.Set("checkUpdates", true); CheckUpdates(false); };
            checkUpdatesBox.Unchecked += (s, e) => Prefs.Set("checkUpdates", false);
            selfUpdateBox.IsChecked = Prefs.On("selfUpdate", true);
            selfUpdateBox.Checked += (s, e) => { Prefs.Set("selfUpdate", true); MaybeSelfUpdate(); };
            selfUpdateBox.Unchecked += (s, e) => Prefs.Set("selfUpdate", false);
            Find<Button>("CheckNow").Click += (s, e) => CheckUpdates(true);
            Find<Button>("UpdateNow").Click += (s, e) => UpdateCompanion(false);
            Find<Button>("OpenCF").Click += (s, e) => OpenUrl(Updates.CurseForge);
            Find<Button>("OpenGH").Click += (s, e) => OpenUrl(latest != null && !string.IsNullOrEmpty(latest.Page) ? latest.Page : Updates.GitHubPage);
            Find<Button>("BannerCF").Click += (s, e) => OpenUrl(Updates.CurseForge);
            Find<Button>("BannerUpdate").Click += (s, e) => UpdateCompanion(false);
            Find<Button>("BannerRestart").Click += (s, e) => Restart(false);
            Find<Button>("BannerHide").Click += (s, e) => { if (latest != null) Prefs.Set("bannerHidden", latest.Tag); RefreshUpdates(); };
            addOnsBox.LostFocus += (s, e) => RefreshUpdates();

            // leftovers from the last update (the old copy may still be closing: try again in a bit)
            try { Updates.Cleanup(Updates.ExePath); } catch { }
            Later("cleanup", 8000, () => { try { Updates.Cleanup(Updates.ExePath); } catch { } });

            RefreshUpdates();
            Later("firstCheck", 2500, () => CheckUpdates(false));
            checkTimer = new DispatcherTimer { Interval = TimeSpan.FromHours(6) };
            checkTimer.Tick += (s, e) => CheckUpdates(false);
            checkTimer.Start();
        }

        static void OpenUrl(string url)
        {
            if (url.StartsWith("https://")) try { System.Diagnostics.Process.Start(url); } catch { }
        }

        bool AddonNewer()
        {
            var have = Updates.AddonVersion(addOnsBox.Text);
            return latest != null && have != null && Versions.Compare(latest.Version, have) > 0;
        }

        bool CompanionNewer() { return latest != null && Versions.Compare(latest.Version, Build.Version) > 0; }

        void CheckUpdates(bool manual)
        {
            if (checking) return;
            if (!manual && checkUpdatesBox.IsChecked != true) return;
            checking = true;
            if (manual) Say("Checking GitHub for a newer Framesmith...");
            System.Threading.ThreadPool.QueueUserWorkItem(_ =>
            {
                string why;
                var r = Updates.Fetch(out why);
                win.Dispatcher.BeginInvoke(new Action(() =>
                {
                    checking = false;
                    lastCheck = DateTime.Now;
                    latestWhy = why;
                    if (r != null) latest = r;
                    RefreshUpdates();
                    if (manual)
                    {
                        if (r == null) Say(why);
                        else if (!CompanionNewer() && !AddonNewer()) Say("You're up to date (newest is " + r.Version + ").");
                        else Say("Framesmith " + r.Version + " is out.");
                    }
                    MaybeSelfUpdate();
                }));
            });
        }

        void MaybeSelfUpdate()
        {
            if (selfUpdateBox.IsChecked == true && CompanionNewer() && latest.HasCompanion && readyVersion != latest.Version) UpdateCompanion(true);
        }

        void UpdateCompanion(bool auto)
        {
            if (updating) return;
            if (readyVersion != null && latest != null && readyVersion == latest.Version) { Restart(false); return; }
            if (latest == null || !CompanionNewer()) { if (!auto) Say("The companion is up to date."); return; }
            if (!latest.HasCompanion) { if (!auto) { Say("That release has no companion download: opening GitHub."); OpenUrl(Updates.GitHubPage); } return; }
            updating = true;
            var r = latest;
            var exe = Updates.ExePath;
            Say("Downloading companion " + r.Version + " from GitHub...");
            System.Threading.ThreadPool.QueueUserWorkItem(_ =>
            {
                string err = null;
                try { Updates.Install(Updates.Download(r, exe), exe); }
                catch (UnauthorizedAccessException) { err = "Can't write next to the companion (" + Path.GetDirectoryName(exe) + "). Get it from GitHub instead."; }
                catch (Exception ex) { err = "Couldn't update the companion: " + ex.Message; }
                win.Dispatcher.BeginInvoke(new Action(() =>
                {
                    updating = false;
                    if (err != null) { Say(err); RefreshUpdates(); return; }
                    readyVersion = r.Version;
                    if (!win.IsVisible) { Restart(true); return; }
                    Say("Companion " + r.Version + " is ready. It starts the next time you open the companion, or Restart now.");
                    RefreshUpdates();
                }));
            });
        }

        void Restart(bool hidden)
        {
            try
            {
                System.Diagnostics.Process.Start(Updates.ExePath, "--updated " + Build.Version + (hidden ? " --tray" : ""));
                quitting = true;
                win.Close();
            }
            catch (Exception ex) { Say("Couldn't restart: " + ex.Message); }
        }

        void RefreshUpdates()
        {
            var have = Updates.AddonVersion(addOnsBox.Text);
            Find<TextBlock>("VerCompanion").Text = Build.Version + (readyVersion != null ? "   (" + readyVersion + " ready: restart to use it)" : "");
            Find<TextBlock>("VerAddon").Text = have ?? "not found in the AddOns folder";
            Find<TextBlock>("VerLatest").Text = latest != null
                ? latest.Version + (latest.Published != null && latest.Published.Length >= 10 ? "   (" + latest.Published.Substring(0, 10) + ")" : "") + (latest.HasCompanion ? "" : "   (no companion download)")
                : (latestWhy ?? (checking ? "checking..." : "not checked yet"));
            Find<TextBlock>("VerChecked").Text = lastCheck == DateTime.MinValue ? "never" : lastCheck.ToString("yyyy-MM-dd HH:mm") + (latest != null && latestWhy != null ? "   (" + latestWhy + ")" : "");
            Find<Button>("UpdateNow").Content = readyVersion != null ? "Restart with " + readyVersion : "Update the companion";
            Find<Button>("UpdateNow").IsEnabled = readyVersion != null || (CompanionNewer() && !updating);

            bool addon = AddonNewer(), companion = CompanionNewer() && readyVersion == null, ready = readyVersion != null;
            var parts = new List<string>();
            if (addon) parts.Add("Framesmith " + latest.Version + " is out (you have " + have + ").");
            if (ready) parts.Add("Companion " + readyVersion + " is downloaded and ready.");
            else if (companion) parts.Add(updating ? "Updating the companion to " + latest.Version + "..." : "Companion " + latest.Version + " is out (this is " + Build.Version + ").");
            bool hidden = latest != null && Prefs.Get("bannerHidden", "") == latest.Tag && !ready;
            var banner = Find<Border>("Banner");
            banner.Visibility = parts.Count > 0 && !hidden ? Visibility.Visible : Visibility.Collapsed;
            Find<TextBlock>("BannerText").Text = string.Join("  ", parts.ToArray());
            Find<Button>("BannerCF").Visibility = addon ? Visibility.Visible : Visibility.Collapsed;
            Find<Button>("BannerUpdate").Visibility = companion && !updating ? Visibility.Visible : Visibility.Collapsed;
            Find<Button>("BannerRestart").Visibility = ready ? Visibility.Visible : Visibility.Collapsed;
            if (tray != null && parts.Count > 0) tray.Text = "Framesmith Companion: update available";
        }

        void MakeTray()
        {
            tray = new System.Windows.Forms.NotifyIcon();
            try { tray.Icon = System.Drawing.Icon.ExtractAssociatedIcon(System.Reflection.Assembly.GetExecutingAssembly().Location); } catch { tray.Icon = System.Drawing.SystemIcons.Application; }
            tray.Text = "Framesmith Companion";
            var menu = new System.Windows.Forms.ContextMenu();
            menu.MenuItems.Add("Open", (s, e) => ShowWindow());
            menu.MenuItems.Add("Quit", (s, e) => { quitting = true; win.Close(); });
            tray.ContextMenu = menu;
            tray.DoubleClick += (s, e) => ShowWindow();
            tray.Visible = true;
        }

        void ShowWindow() { win.Show(); if (win.WindowState == WindowState.Minimized) win.WindowState = WindowState.Normal; win.Activate(); }

        void Quit()
        {
            quitting = true;
            if (tray != null) { tray.Visible = false; tray.Dispose(); tray = null; }
            Application.Current.Shutdown();
        }

        void Say(string text) { status.Text = text; }

        void BrowseSaved()
        {
            var d = new OpenFileDialog { Filter = "Framesmith.lua|Framesmith.lua|Lua files|*.lua", Title = "WTF\\Account\\<account>\\SavedVariables\\Framesmith.lua" };
            if (d.ShowDialog(win) == true) { savedBox.Text = d.FileName; Prefs.Set("saved", d.FileName); ReloadExports(); WatchSaved(); }
        }

        void BrowseAddOns()
        {
            using (var d = new System.Windows.Forms.FolderBrowserDialog { Description = "The game's Interface\\AddOns folder" })
                if (d.ShowDialog() == System.Windows.Forms.DialogResult.OK) { addOnsBox.Text = d.SelectedPath; Prefs.Set("addons", d.SelectedPath); ScanDesigns(); WatchDesigns(); }
        }

        // ---------------- Exports ----------------
        void ReloadExports()
        {
            exportList.ItemsSource = null;
            if (!File.Exists(savedBox.Text)) { Say("No Framesmith saved data yet: save an export in game and /reload."); return; }
            List<Export> list;
            try { list = Exports.Read(savedBox.Text); }
            catch (Exception ex) { Say("Couldn't read the saved data: " + ex.Message); return; }
            exportList.ItemsSource = list;
            if (list.Count > 0) exportList.SelectedIndex = 0;
            Say(list.Count + " export(s) in " + savedBox.Text);
            if (autoWrite.IsChecked == true)
                foreach (var x in list)
                    if (x.Kind == "addon" && autoWritten.Add(x.Folder + "|" + x.At.Ticks))
                    {
                        try { Say(WriteExport(x)); } catch (Exception ex) { Say(ex.Message); }
                    }
        }

        string WriteExport(Export x)
        {
            var r = Exports.Write(x, addOnsBox.Text);
            string design;
            if (x.Files.TryGetValue("Design.lua", out design)) lastHash[x.Folder] = Text.Hash(design.Replace("\r\n", "\n").Replace("\n", "\r\n"));
            ScanDesigns();
            return r;
        }

        void WatchSaved()
        {
            if (savedWatcher != null) { savedWatcher.Dispose(); savedWatcher = null; }
            if (!File.Exists(savedBox.Text)) return;
            savedWatcher = new FileSystemWatcher(Path.GetDirectoryName(savedBox.Text), "Framesmith.lua");
            savedWatcher.NotifyFilter = NotifyFilters.LastWrite | NotifyFilters.Size;
            savedWatcher.Changed += (s, e) => Later("saved", 700, ReloadExports);
            savedWatcher.EnableRaisingEvents = true;
        }

        void WriteSelected()
        {
            var x = exportList.SelectedItem as Export;
            if (x == null) return;
            if (!Directory.Exists(addOnsBox.Text)) { Say("Pick the AddOns folder first."); return; }
            if (x.Kind != "addon") { SaveAs(); return; }
            var dir = Path.Combine(addOnsBox.Text, x.Folder);
            if (!Exports.MadeByFramesmith(dir) &&
                MessageBox.Show(win, dir + " already has files Framesmith didn't make. Write over them? (The old files are kept in a backup folder.)",
                    "Framesmith Companion", MessageBoxButton.YesNo, MessageBoxImage.Warning) != MessageBoxResult.Yes) return;
            try { Say(WriteExport(x) + ". /reload in game."); }
            catch (Exception ex) { Say(ex.Message); }
        }

        void SaveAs()
        {
            var x = exportList.SelectedItem as Export;
            if (x == null) return;
            var lua = x.Files.Keys.FirstOrDefault(k => k.EndsWith(".lua") && k != "Design.lua");
            if (lua == null) return;
            var d = new SaveFileDialog { FileName = lua, Filter = "Lua|*.lua" };
            if (d.ShowDialog(win) == true)
            {
                File.WriteAllText(d.FileName, x.Files[lua].Replace("\r\n", "\n").Replace("\n", "\r\n"), Text.Utf8);
                Say("Saved " + d.FileName);
            }
        }

        // ---------------- Watching ----------------
        void ScanDesigns()
        {
            var always = Prefs.Set("always");
            var have = new HashSet<string>();
            if (Directory.Exists(addOnsBox.Text))
            {
                foreach (var dir in Directory.GetDirectories(addOnsBox.Text))
                {
                    var folder = Path.GetFileName(dir);
                    if (string.Equals(folder, "Framesmith", StringComparison.OrdinalIgnoreCase)) continue;
                    var design = Path.Combine(dir, "Design.lua");
                    if (!File.Exists(design)) continue;
                    string text;
                    try { text = Text.Read(design); } catch { continue; }
                    if (!Inbox.IsDesign(text)) continue;
                    have.Add(folder);
                    var w = watched.FirstOrDefault(x => x.Folder == folder);
                    if (w == null) { w = new Watched { Folder = folder }; watched.Add(w); }
                    w.Changed = File.GetLastWriteTime(design).ToString("yyyy-MM-dd HH:mm");
                    w.Always = always.Contains(folder);
                    if (!lastHash.ContainsKey(folder)) lastHash[folder] = Text.Hash(text);
                }
            }
            foreach (var w in watched.Where(x => !have.Contains(x.Folder)).ToList()) watched.Remove(w);
            foreach (var e in Inbox.Load(addOnsBox.Text))
            {
                var w = watched.FirstOrDefault(x => x.Folder == e.Folder);
                if (w != null) w.Sent = new DateTime(1970, 1, 1, 0, 0, 0, DateTimeKind.Utc).AddSeconds(e.At).ToLocalTime().ToString("yyyy-MM-dd HH:mm");
            }
        }

        void WatchDesigns()
        {
            if (designWatcher != null) { designWatcher.Dispose(); designWatcher = null; }
            if (watchBox.IsChecked != true || !Directory.Exists(addOnsBox.Text)) { Say(watchBox.IsChecked == true ? "Pick the AddOns folder to watch." : "Not watching."); return; }
            designWatcher = new FileSystemWatcher(addOnsBox.Text, "Design.lua");
            designWatcher.IncludeSubdirectories = true;
            designWatcher.NotifyFilter = NotifyFilters.LastWrite | NotifyFilters.Size | NotifyFilters.FileName;
            FileSystemEventHandler h = (s, e) =>
            {
                var folder = Path.GetFileName(Path.GetDirectoryName(e.FullPath));
                if (string.IsNullOrEmpty(folder) || string.Equals(folder, "Framesmith", StringComparison.OrdinalIgnoreCase)) return;
                if (!string.Equals(Path.GetDirectoryName(Path.GetDirectoryName(e.FullPath)), addOnsBox.Text.TrimEnd('\\'), StringComparison.OrdinalIgnoreCase)) return;
                win.Dispatcher.BeginInvoke(new Action(() => Later("design:" + folder, 600, () => DesignChanged(folder))));
            };
            designWatcher.Changed += h;
            designWatcher.Created += h;
            designWatcher.Renamed += (s, e) => h(s, e);
            designWatcher.EnableRaisingEvents = true;
        }

        void Later(string key, int ms, Action fn)
        {
            if (!win.Dispatcher.CheckAccess()) { win.Dispatcher.BeginInvoke(new Action(() => Later(key, ms, fn))); return; }
            DispatcherTimer t;
            if (pending.TryGetValue(key, out t)) t.Stop();
            t = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(ms) };
            t.Tick += (s, e) => { ((DispatcherTimer)s).Stop(); pending.Remove(key); try { fn(); } catch (Exception ex) { Say(ex.Message); } };
            pending[key] = t;
            t.Start();
        }

        void DesignChanged(string folder)
        {
            var path = Path.Combine(addOnsBox.Text, folder, "Design.lua");
            if (!File.Exists(path)) return;
            string text;
            try { text = Text.Read(path); } catch { return; }
            if (!Inbox.IsDesign(text)) return;
            var hash = Text.Hash(text);
            string old;
            if (lastHash.TryGetValue(folder, out old) && old == hash) return; // the same (or written by us)
            lastHash[folder] = hash;
            ScanDesigns();
            if (Prefs.Set("always").Contains(folder)) { SendDesign(folder); return; }
            ShowToast(folder);
        }

        void SendDesign(string folder)
        {
            try
            {
                Say(Inbox.Send(addOnsBox.Text, folder));
                ScanDesigns();
                if (tray != null && !win.IsVisible) tray.ShowBalloonTip(3000, "Framesmith Companion", "Sent " + folder + ". /reload in game to load it in.", System.Windows.Forms.ToolTipIcon.Info);
            }
            catch (Exception ex) { Say(ex.Message); }
        }

        void SetAlways(string folder, bool on)
        {
            var set = Prefs.Set("always");
            if (on) set.Add(folder); else set.Remove(folder);
            Prefs.SetSet("always", set);
            ScanDesigns();
            Say(on ? folder + ": changes are sent to Framesmith by themselves." : folder + ": asks first when it changes.");
        }

        void OpenDesign(string folder)
        {
            var path = Path.Combine(addOnsBox.Text, folder, "Design.lua");
            if (File.Exists(path)) System.Diagnostics.Process.Start("explorer.exe", "/select,\"" + path + "\"");
        }

        void ShowToast(string folder)
        {
            var t = (Window)XamlReader.Parse(Ui.ToastXaml);
            ((TextBlock)t.FindName("Msg")).Text = folder + "'s design changed (Design.lua). Send it to Framesmith? It loads in after /reload, and Framesmith asks what to do with it.";
            ((Button)t.FindName("Send")).Click += (s, e) => { t.Close(); SendDesign(folder); };
            ((Button)t.FindName("Always")).Click += (s, e) => { t.Close(); SetAlways(folder, true); SendDesign(folder); };
            ((Button)t.FindName("Look")).Click += (s, e) => OpenDesign(folder);
            ((Button)t.FindName("Ignore")).Click += (s, e) => { t.Close(); Say("Ignored the change to " + folder + "."); };
            t.Loaded += (s, e) =>
            {
                var area = SystemParameters.WorkArea;
                t.Left = area.Right - t.ActualWidth - 12;
                t.Top = area.Bottom - t.ActualHeight - 12;
            };
            t.Show();
        }
    }

    public static class Program
    {
        [STAThread]
        public static int Main(string[] args)
        {
            if (args.Length > 0 && args[0].StartsWith("--") && args[0] != "--updated" && args[0] != "--tray") return Cli(args);
            new Companion().Run(args);
            return 0;
        }

        static string Opt(string[] args, string name)
        {
            int i = Array.IndexOf(args, name);
            return i >= 0 && i + 1 < args.Length ? args[i + 1] : null;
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
                        report.AppendLine(x.Folder + "\t" + x.Kind + "\t" + x.Project + "\t" + x.FileList + "\t" + (Exports.Check(x) ?? "ok"));
                        foreach (var f in x.Files) report.AppendLine("  " + f.Key + " " + f.Value.Length + " chars");
                    }
                }
                else if (args[0] == "--write")
                {
                    var x = Exports.Read(args[1]).FirstOrDefault(e => e.Folder == args[3]);
                    if (x == null) throw new InvalidOperationException("No export named " + args[3]);
                    report.AppendLine(Exports.Write(x, args[2]));
                }
                else if (args[0] == "--send")
                {
                    report.AppendLine(Inbox.Send(args[1], args[2]));
                }
                else if (args[0] == "--version")
                {
                    report.AppendLine(Build.Version);
                }
                else if (args[0] == "--compare")
                {
                    report.AppendLine(Versions.Compare(args[1], args[2]).ToString(CultureInfo.InvariantCulture));
                }
                else if (args[0] == "--url-ok")
                {
                    Uri u;
                    report.AppendLine("asset " + (Updates.AssetUrlOk(args[1]) ? "ok" : "no"));
                    report.AppendLine("host " + (Uri.TryCreate(args[1], UriKind.Absolute, out u) && Updates.HostOk(u) ? "ok" : "no"));
                }
                else if (args[0] == "--release" || args[0] == "--check")
                {
                    Release r;
                    if (args[0] == "--release") r = Updates.Parse(Text.Read(args[1]));
                    else
                    {
                        string why;
                        r = Updates.Fetch(out why);
                        if (r == null) { report.AppendLine("none " + why); r = null; }
                    }
                    if (r != null)
                    {
                        var addon = Opt(args, "--addon");
                        var mine = Opt(args, "--companion") ?? Build.Version;
                        report.AppendLine("tag " + r.Tag);
                        report.AppendLine("version " + r.Version);
                        report.AppendLine("page " + r.Page);
                        report.AppendLine("asset " + (r.HasCompanion ? r.AssetName + " " + r.AssetSize + " " + r.AssetUrl : "none"));
                        report.AppendLine("repo " + r.RepoPath);
                        report.AppendLine("asset-url-ok " + (r.HasCompanion && Updates.AssetUrlOk(r.AssetUrl, r.RepoPath) ? "yes" : "no"));
                        report.AppendLine("digest " + (r.AssetDigest ?? "none"));
                        report.AppendLine("companion-newer " + (Versions.Compare(r.Version, mine) > 0 ? "yes" : "no"));
                        if (addon != null) report.AppendLine("addon-newer " + (Versions.Compare(r.Version, addon) > 0 ? "yes" : "no"));
                    }
                }
                else if (args[0] == "--verify")
                {
                    var bad = Updates.Verify(args[1], Updates.Parse(Text.Read(args[2])));
                    report.AppendLine(bad == null ? "verified" : "rejected " + bad);
                }
                else if (args[0] == "--install")
                {
                    var target = Opt(args, "--target") ?? Updates.ExePath;
                    var said = Updates.AskVersion(args[1]);
                    if (said == null) throw new InvalidOperationException(args[1] + " didn't answer --version");
                    report.AppendLine("new copy says " + said);
                    Updates.Install(args[1], target);
                    report.AppendLine("installed into " + target + " (old copy " + target + ".old)");
                }
                else if (args[0] == "--cleanup")
                {
                    report.AppendLine("removed " + Updates.Cleanup(Opt(args, "--target") ?? Updates.ExePath));
                }
                else throw new ArgumentException("Unknown option " + args[0]);
            }
            catch (Exception ex) { report.AppendLine("ERROR " + ex.Message); code = 1; }
            if (reportPath != null) File.WriteAllText(reportPath, report.ToString());
            return code;
        }
    }
}
