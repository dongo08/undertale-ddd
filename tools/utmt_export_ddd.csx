using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;
using UndertaleModLib;
using UndertaleModLib.Models;
using UndertaleModLib.Util;

EnsureDataLoaded();

string root = @"E:\game_program\Godot\program\undertale-ddd\UnpackedDDD";
string spriteDir = Path.Combine(root, "sprites");
string soundDir = Path.Combine(root, "sounds");
string bgDir = Path.Combine(root, "backgrounds");
string fontDir = Path.Combine(root, "fonts");
string shaderDir = Path.Combine(root, "shaders");
string metaDir = Path.Combine(root, "metadata");
foreach (string d in new[] { spriteDir, soundDir, bgDir, fontDir, shaderDir, metaDir })
    Directory.CreateDirectory(d);

var jsonOpts = new JsonSerializerOptions { WriteIndented = true };

// ---- Sprites -------------------------------------------------------------
var spriteList = new List<Dictionary<string, object>>();
using (var worker = new TextureWorker())
{
    foreach (UndertaleSprite spr in Data.Sprites)
    {
        if (spr is null) continue;
        string name = spr.Name?.Content ?? "sprite";
        string safe = string.Join("_", name.Split(Path.GetInvalidFileNameChars()));
        string dir = Path.Combine(spriteDir, safe);
        Directory.CreateDirectory(dir);

        var frames = new List<Dictionary<string, object>>();
        for (int i = 0; i < spr.Textures.Count; i++)
        {
            var entry = spr.Textures[i];
            if (entry?.Texture is null) continue;
            string file = Path.Combine(dir, $"{safe}_{i}.png");
            try
            {
                worker.ExportAsPNG(entry.Texture, file, null, true);
                frames.Add(new Dictionary<string, object> {
                    ["index"] = i,
                    ["file"] = file.Substring(root.Length + 1).Replace('\\', '/'),
                    ["width"] = entry.Texture.SourceWidth,
                    ["height"] = entry.Texture.SourceHeight,
                    ["target_x"] = entry.Texture.TargetX,
                    ["target_y"] = entry.Texture.TargetY,
                    ["target_width"] = entry.Texture.TargetWidth,
                    ["target_height"] = entry.Texture.TargetHeight,
                    ["bounding_width"] = entry.Texture.BoundingWidth,
                    ["bounding_height"] = entry.Texture.BoundingHeight
                });
            }
            catch (Exception e)
            {
                frames.Add(new Dictionary<string, object> { ["index"] = i, ["error"] = e.Message });
            }
        }

        spriteList.Add(new Dictionary<string, object> {
            ["name"] = name,
            ["width"] = spr.Width,
            ["height"] = spr.Height,
            ["origin_x"] = spr.OriginX,
            ["origin_y"] = spr.OriginY,
            ["margin_left"] = spr.MarginLeft,
            ["margin_right"] = spr.MarginRight,
            ["margin_top"] = spr.MarginTop,
            ["margin_bottom"] = spr.MarginBottom,
            ["bbox_mode"] = spr.BBoxMode.ToString(),
            ["playback_speed"] = spr.GMS2PlaybackSpeed,
            ["playback_speed_type"] = spr.GMS2PlaybackSpeedType.ToString(),
            ["sprite_type"] = spr.SSpriteType.ToString(),
            ["frames"] = frames
        });
    }
}

// ---- Backgrounds ---------------------------------------------------------
var bgList = new List<Dictionary<string, object>>();
using (var worker = new TextureWorker())
{
    foreach (UndertaleBackground bg in Data.Backgrounds)
    {
        if (bg?.Texture is null) continue;
        string name = bg.Name?.Content ?? "background";
        string safe = string.Join("_", name.Split(Path.GetInvalidFileNameChars()));
        string file = Path.Combine(bgDir, $"{safe}.png");
        try { worker.ExportAsPNG(bg.Texture, file); } catch { }
        bgList.Add(new Dictionary<string, object> {
            ["name"] = name,
            ["file"] = file.Substring(root.Length + 1).Replace('\\', '/'),
            ["width"] = bg.Texture.SourceWidth,
            ["height"] = bg.Texture.SourceHeight
        });
    }
}

// ---- Fonts ---------------------------------------------------------------
var fontList = new List<Dictionary<string, object>>();
using (var worker = new TextureWorker())
{
    foreach (UndertaleFont font in Data.Fonts)
    {
        if (font is null) continue;
        string name = font.Name?.Content ?? "font";
        string safe = string.Join("_", name.Split(Path.GetInvalidFileNameChars()));
        string png = Path.Combine(fontDir, $"{safe}.png");
        string csv = Path.Combine(fontDir, $"{safe}.csv");
        try
        {
            if (font.Texture is not null) worker.ExportAsPNG(font.Texture, png);
            using (var w = new StreamWriter(csv))
            {
                w.WriteLine("char,source_x,source_y,w,h,shift,offset");
                foreach (var g in font.Glyphs)
                    w.WriteLine($"{g.Character},{g.SourceX},{g.SourceY},{g.SourceWidth},{g.SourceHeight},{g.Shift},{g.Offset}");
            }
        }
        catch { }
        fontList.Add(new Dictionary<string, object> {
            ["name"] = name,
            ["display_name"] = font.DisplayName,
            ["em_size"] = font.EmSize,
            ["bold"] = font.Bold,
            ["italic"] = font.Italic,
            ["glyph_count"] = font.Glyphs.Count
        });
    }
}

// ---- Sounds --------------------------------------------------------------
var soundList = new List<Dictionary<string, object>>();
foreach (UndertaleSound snd in Data.Sounds)
{
    if (snd is null) continue;
    string name = snd.Name?.Content ?? "sound";
    string safe = string.Join("_", name.Split(Path.GetInvalidFileNameChars()));
    bool compressed = snd.Flags.HasFlag(UndertaleSound.AudioEntryFlags.IsCompressed);
    bool embedded = snd.Flags.HasFlag(UndertaleSound.AudioEntryFlags.IsEmbedded);
    string ext = (!embedded && !compressed) || compressed ? ".ogg" : ".wav";
    string outFile = Path.Combine(soundDir, safe + ext);
    string status = "external";
    if (snd.AudioFile?.Data is not null)
    {
        try { File.WriteAllBytes(outFile, snd.AudioFile.Data); status = "embedded"; }
        catch (Exception e) { status = "error: " + e.Message; }
    }
    else if (!embedded)
    {
        string external = snd.File?.Content;
        if (!string.IsNullOrWhiteSpace(external))
        {
            if (!Path.HasExtension(external)) external += ext;
            string src = Path.Combine(Path.GetDirectoryName(FilePath) ?? "", external);
            try { if (File.Exists(src)) { File.Copy(src, outFile, true); status = "copied"; } }
            catch (Exception e) { status = "error: " + e.Message; }
        }
    }
    soundList.Add(new Dictionary<string, object> {
        ["name"] = name,
        ["file"] = outFile.Substring(root.Length + 1).Replace('\\', '/'),
        ["status"] = status,
        ["type"] = snd.Type?.Content ?? "",
        ["group_id"] = snd.GroupID,
        ["audio_id"] = snd.AudioID,
        ["volume"] = snd.Volume,
        ["pitch"] = snd.Pitch,
        ["compressed"] = compressed,
        ["embedded"] = embedded
    });
}

// ---- Shaders -------------------------------------------------------------
var shaderList = new List<Dictionary<string, object>>();
foreach (UndertaleShader sh in Data.Shaders)
{
    if (sh is null) continue;
    string name = sh.Name?.Content ?? "shader";
    string safe = string.Join("_", name.Split(Path.GetInvalidFileNameChars()));
    string dir = Path.Combine(shaderDir, safe);
    Directory.CreateDirectory(dir);
    try
    {
        File.WriteAllText(Path.Combine(dir, "GLSL_ES_Vertex.glsl"), sh.GLSL_ES_Vertex?.Content ?? "");
        File.WriteAllText(Path.Combine(dir, "GLSL_ES_Fragment.glsl"), sh.GLSL_ES_Fragment?.Content ?? "");
        File.WriteAllText(Path.Combine(dir, "GLSL_Vertex.glsl"), sh.GLSL_Vertex?.Content ?? "");
        File.WriteAllText(Path.Combine(dir, "GLSL_Fragment.glsl"), sh.GLSL_Fragment?.Content ?? "");
        File.WriteAllText(Path.Combine(dir, "HLSL9_Vertex.hlsl"), sh.HLSL9_Vertex?.Content ?? "");
        File.WriteAllText(Path.Combine(dir, "HLSL9_Fragment.hlsl"), sh.HLSL9_Fragment?.Content ?? "");
    }
    catch { }
    shaderList.Add(new Dictionary<string, object> { ["name"] = name, ["type"] = sh.Type.ToString() });
}

// ---- Game object catalogue ----------------------------------------------
var objectList = new List<Dictionary<string, object>>();
foreach (UndertaleGameObject obj in Data.GameObjects)
{
    if (obj is null) continue;
    objectList.Add(new Dictionary<string, object> {
        ["name"] = obj.Name?.Content ?? "",
        ["sprite"] = obj.Sprite?.Name?.Content ?? "",
        ["parent"] = obj.ParentId?.Name?.Content ?? "",
        ["visible"] = obj.Visible,
        ["persistent"] = obj.Persistent,
        ["solid"] = obj.Solid
    });
}

var roomList = new List<Dictionary<string, object>>();
foreach (UndertaleRoom room in Data.Rooms)
{
    if (room is null) continue;
    roomList.Add(new Dictionary<string, object> {
        ["name"] = room.Name?.Content ?? "",
        ["caption"] = room.Caption?.Content ?? "",
        ["width"] = room.Width,
        ["height"] = room.Height,
        ["layer_count"] = room.Layers?.Count ?? 0
    });
}

var roomOrder = new List<string>();
try
{
    foreach (var r in Data.GeneralInfo.RoomOrder)
        roomOrder.Add(r.Resource?.Name?.Content ?? r.ToString());
}
catch { }

var catalogue = new Dictionary<string, object> {
    ["project"] = Data.GeneralInfo.Name?.Content ?? "",
    ["file_name"] = Data.GeneralInfo.FileName?.Content ?? "",
    ["is_gms2"] = Data.IsGameMaker2(),
    ["bytecode_version"] = Data.GeneralInfo.BytecodeVersion,
    ["room_order"] = roomOrder,
    ["rooms"] = roomList,
    ["objects"] = objectList,
    ["sprites"] = spriteList,
    ["backgrounds"] = bgList,
    ["fonts"] = fontList,
    ["sounds"] = soundList,
    ["shaders"] = shaderList
};
File.WriteAllText(Path.Combine(metaDir, "catalogue.json"), JsonSerializer.Serialize(catalogue, jsonOpts));

// A small text index that makes searching exported assets easy.
var index = new StringBuilder();
index.AppendLine("# Undertale DDD v1.0 - exported asset index");
index.AppendLine($"Project: {Data.GeneralInfo.Name?.Content}");
index.AppendLine($"Sprites: {spriteList.Count}  Sounds: {soundList.Count}  Rooms: {roomList.Count}  Objects: {objectList.Count}");
index.AppendLine();
index.AppendLine("## Sprites");
foreach (var s in spriteList)
{
    string name = (string)s["name"];
    if (name.Contains("eanaro", StringComparison.OrdinalIgnoreCase) ||
        name.Contains("soul", StringComparison.OrdinalIgnoreCase) ||
        name.Contains("bullet", StringComparison.OrdinalIgnoreCase) ||
        name.Contains("digital", StringComparison.OrdinalIgnoreCase))
        index.AppendLine($"{name}  {s["width"]}x{s["height"]}  origin=({s["origin_x"]},{s["origin_y"]})");
}
index.AppendLine();
index.AppendLine("## Sounds");
foreach (var s in soundList)
    index.AppendLine($"{s["name"]}  -> {s["file"]}  [{s["status"]}]");
File.WriteAllText(Path.Combine(metaDir, "index.txt"), index.ToString());

return $"Exported {spriteList.Count} sprites, {soundList.Count} sounds, {bgList.Count} backgrounds, {fontList.Count} fonts, {shaderList.Count} shaders to {root}";
