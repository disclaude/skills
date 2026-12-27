#!/usr/bin/env perl
# Breaks the line where SwiftLint reports too many arguments or parameters, then lets swift format put each on a line
# of its own. SwiftLint 0.65.1 finds these places but cannot correct them. Run it before swift format, the
# other way round leaves a few signatures uglier.
use strict;
use warnings;
use open qw(:std :encoding(UTF-8));

my $swiftlint = $ENV{SWIFTLINT} // 'swiftlint';

sub slurp { my ($file) = @_; open(my $in, '<', $file) or die "$file: $!"; local $/; return <$in>; }
sub spill { my ($file, $text) = @_; open(my $out, '>', $file) or die "$file: $!"; print $out $text; close($out); }

# file => [[line, column, rule], ...], the last place first, so that the ones before it keep their position.
sub places {
    my %found;
    for (`"$swiftlint" lint --quiet --reporter csv`) {
        next unless /^(.*?),(\d+),(\d+),.*,(multiline_call_arguments|multiline_parameters)$/;
        push @{ $found{$1} }, [$2, $3, $4];
    }
    @$_ = sort { $b->[0] <=> $a->[0] || $b->[1] <=> $a->[1] } @$_ for values %found;
    return \%found;
}

# False if the result is no Swift any more; the file then stays as it was.
sub broken {
    my ($file, @places) = @_;
    my $before = slurp($file);
    my @lines = split /^/, $before;
    for (@places) {
        my ($line, $column, $rule) = @$_;
        # A call is reported at the argument, a declaration at its keyword.
        my $at = $rule eq 'multiline_parameters' ? index($lines[$line - 1], '(', $column - 1) + 1 : $column - 1;
        substr($lines[$line - 1], $at, 0) = "\n" if $at > 0;
    }
    spill($file, join('', @lines));
    return 1 if system("swift format --in-place '$file' 2>/dev/null") == 0;
    spill($file, $before);
    return 0;
}

my ($found, $progress) = (places(), 1);
# A nested call needs another round.
while (%$found && $progress) {
    $progress = 0;
    for my $file (sort keys %$found) {
        my @places = @{ $found->{$file} };
        my $before = slurp($file);
        # Inside the interpolation of a text no break is allowed: such a place stays for a person, the others go on.
        broken($file, @places) or do { broken($file, $_) and last for @places };
        $progress = 1 if slurp($file) ne $before;
    }
    $found = places();
}
exit 0 unless %$found;
for my $file (sort keys %$found) { print STDERR "break by hand: $file:$_->[0]\n" for @{ $found->{$file} } }
exit 1;
