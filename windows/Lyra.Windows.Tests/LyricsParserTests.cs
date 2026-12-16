using Lyra.Windows.Lyrics;
using Xunit;

namespace Lyra.Windows.Tests;

public class LyricsParserTests
{
    private const string SampleLrc = """
        [ar:Test Artist]
        [00:01.00]Hello brave new world
        [00:05.50]Second line here
        [00:09.00]
        [00:10.25]Third <00:10.50>line with tags
        """;

    [Fact]
    public void ParsesTimedLinesSkippingMetadataAndEmpty()
    {
        var lines = LyricsParser.Parse(SampleLrc);
        Assert.Equal(3, lines.Count);
        Assert.Equal(1.0, lines[0].StartTime, 3);
        Assert.Equal(5.5, lines[1].StartTime, 3);
        Assert.Equal(10.25, lines[2].StartTime, 3);
    }

    [Fact]
    public void WordTimingsAreMonotonicAndFillLineSpan()
    {
        var lines = LyricsParser.Parse(SampleLrc);
        var first = lines[0];
        Assert.Equal(new[] { "Hello", "brave", "new", "world" }, first.Words.Select(w => w.Text));
        for (int i = 1; i < first.Words.Count; i++)
            Assert.True(first.Words[i].StartTime >= first.Words[i - 1].StartTime);
        Assert.Equal(5.5, first.Words[^1].EndTime, 3);
        Assert.Equal(1.0, first.Words[0].StartTime, 3);
    }

    [Fact]
    public void StripsEnhancedLrcWordTags()
    {
        var lines = LyricsParser.Parse(SampleLrc);
        Assert.Equal("Third line with tags", lines[2].Text);
    }

    [Fact]
    public void LastLineGetsFourSecondDuration()
    {
        var lines = LyricsParser.Parse(SampleLrc);
        Assert.Equal(14.25, lines[2].Words[^1].EndTime, 3);
    }

    [Fact]
    public void EmptyInputProducesNoLines()
    {
        Assert.Empty(LyricsParser.Parse(""));
        Assert.Empty(LyricsParser.Parse("no timestamps here"));
    }

    [Fact]
    public void SortsOutOfOrderLines()
    {
        var lines = LyricsParser.Parse("[00:10.00]Later\n[00:02.00]Earlier");
        Assert.Equal(2, lines.Count);
        Assert.Equal("Earlier", lines[0].Text);
        Assert.Equal("Later", lines[1].Text);
    }
}
