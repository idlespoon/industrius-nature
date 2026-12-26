#!/usr/bin/perl
# Builds every weapon, blade, power and shield sound from the packs on this computer and from generated tones.
# Usage: perl tools/arms/make_sounds.pl <folder with the packs, .../IN/assets/sounds> [part of a name]
# Writes assets/scifi_runtime/sounds/arms/<name>_<take>.ogg, all to the same loudness. That folder stays off GitHub.
use strict; use warnings;
my ($src, $only) = @ARGV; $only //= '';
my $out = 'assets/scifi_runtime/sounds/arms'; mkdir $out;
my $k = 'assets/scifi_runtime/sounds';
my $s = "$src/sonniss_gdc2026_inbox"; my $e = "$s/Epic Stock Media -"; my $m = "$src/industrial-machinery-sfx"; my $f = "$src/Factory_Automation_SFX_Pack/OGG";
sub one { my ($p) = @_; $p =~ s/([ ,&()'])/\\$1/g; my @g = glob($p); die "missing: $p" unless @g; return $g[0]; }
my %pack = (
	swing => one("$s/David Dumais Audio*/METLFric*.wav"), hitmetal => one("$s/David Dumais Audio*/METLImpt*.wav"), whip => one("$s/David Dumais Audio*/WEAPWhip*.wav"),
	thud => one("$s/David Dumais Audio*/SWSH*.wav"), elec => one("$e Elemental*/ELECMisc*.wav"), fire => one("$e Elemental*/FIREWhsh*.wav"), glass => one("$e Elemental*/GLASMvmt*.wav"),
	ice => one("$e Tower*/ICEBrk*.wav"), slice => one("$e Tower*/DSGNStngr*.wav"), boom => one("$e Anime*/EXPLDsgn*.wav"), latch => one("$e HD Lock*/MECHLtch*.wav"),
	spell => one("$e Fantasy*/MAGAngl*.wav"), click => one("$e Board*/UIClick*.wav"), tap => one("$e HD Game*/METLImpt*.wav"),
	weld => "$m/welding_arc_short_01.wav", weldlong => "$m/welding_arc_01.wav", hum => "$m/power_hum_start_01.wav",
	zap => "$f/03_Industrial_Robots/spot_welder_zap.ogg", grab => "$f/03_Industrial_Robots/robot_gripper_close.ogg", let => "$f/03_Industrial_Robots/robot_gripper_open.ogg",
	air => "$f/03_Industrial_Robots/pneumatic_piston_push.ogg", air2 => "$f/03_Industrial_Robots/pneumatic_piston_return.ogg", clunk => "$f/04_Assembly_Production/panel_fit_clunk.ogg",
	snap => "$f/04_Assembly_Production/part_snap_in.ogg", switch => "$f/01_Industrial_Machines/heavy_switch_on.ogg", short => "$f/05_Malfunctions_Alarms/electrical_short.ogg",
	up => "$f/01_Industrial_Machines/machine_power_up.ogg", down => "$f/01_Industrial_Machines/machine_power_down.ogg",
);
for my $n (qw(laserSmall laserLarge laserRetro explosionCrunch forceField impactMetal thrusterFire)) { $pack{"$n$_"} = "$k/${n}_00$_.ogg" for 0..4; }
$pack{"low$_"} = "$k/lowFrequency_explosion_00$_.ogg" for 0..1;
my ($take, $bend); my $made = 0; my @report;
# How much to raise a clip so that its loudest point is full.
my %level; sub level { my ($n) = @_; return $level{$n} if defined $level{$n}; open(my $h, "-|", "ffmpeg -hide_banner -i \"$pack{$n}\" -t 6 -af volumedetect -f null - 2>&1"); my $top = 0; while (<$h>) { $top = $1 if /max_volume: (-?[\d.]+)/; } close $h; return $level{$n} = -$top; }
# A clip: name, pitch, loudness 0-1, then options: at (delay), from, len, fx (extra filters).
sub clip { my ($n, $p, $v, %o) = @_; die "no clip $n" unless $pack{$n}; my $r = int(44100 * $p * $bend); my $len = $o{len} // 1.2; my $fade = $len * 0.45;
	return [['-i', $pack{$n}], "aformat=channel_layouts=mono,aresample=44100,silenceremove=start_periods=1:start_threshold=-45dB,atrim=start=".($o{from} // 0).",asetpts=PTS-STARTPTS,asetrate=$r,aresample=44100,atrim=end=$len,afade=t=out:st=".($len - $fade).":d=$fade,"."volume=".level($n)."dB,".($o{fx} ? "$o{fx}," : '')."volume=$v,adelay=".int(1000 * ($o{at} // 0))]; }
# A falling or rising tone from one pitch to another, dying away at a speed.
sub tone { my ($a, $b, $speed, $v, %o) = @_; my $d = $o{len} // 0.5; $a *= $bend; $b *= $bend; my $ph = "2*PI*($b*t+(".($a - $b).")/$speed*(1-exp(-$speed*t)))"; my $die = $o{die} // $speed;
	return [['-f', 'lavfi', '-i', "aevalsrc='sin($ph".($o{buzz} ? "+$o{buzz}*sin($ph*2.01)" : '').")*exp(-$die*t)':d=$d:s=44100"], ($o{fx} ? "$o{fx}," : '')."volume=$v,adelay=".int(1000 * ($o{at} // 0))]; }
sub hiss { my ($d, $v, %o) = @_; my $sd = 7 + $take * 13; return [['-f', 'lavfi', '-i', "anoisesrc=d=$d:c=".($o{c} // 'white').":seed=$sd:r=44100"], "afade=t=out:st=0:d=$d:curve=exp,".($o{fx} ? "$o{fx}," : '')."volume=$v,adelay=".int(1000 * ($o{at} // 0))]; }
sub cue { my ($name, $takes, $len, $make) = @_; return if index($name, $only) < 0;
	for my $now (1..$takes) { $take = $now; $bend = (0, 1.0, 0.93, 1.07, 0.97)[$take]; my @l = $make->(); my (@in, @ch); my $i = 0;
		for (@l) { push @in, @{$_->[0]}; push @ch, "[$i:a]$_->[1]\[a$i]"; $i++; }
		my $g = join(';', @ch).';'.join('', map { "[a$_]" } 0..$i-1)."amix=inputs=$i:normalize=0:duration=longest,highpass=f=35,atrim=end=$len,afade=t=out:st=".($len * 0.7).":d=".($len * 0.3)."[o]";
		my $tmp = "$out/tmp.wav"; system('ffmpeg', '-v', 'error', '-y', @in, '-filter_complex', $g, '-map', '[o]', '-ac', '1', '-ar', '44100', $tmp) == 0 or die "failed $name";
		open(my $h, '-|', "ffmpeg -hide_banner -i \"$tmp\" -af astats=length=0.05:measure_perchannel=none -f null - 2>&1"); my $rms = -99; while (<$h>) { $rms = $1 if /RMS peak dB: (-?[\d.]+)/; } close $h; die "silent $name $take" if $rms < -60;
		my $gain = -13 - $rms; my $file = "$out/${name}_$take.ogg";
		system('ffmpeg', '-v', 'error', '-y', '-i', $tmp, '-af', "volume=${gain}dB,alimiter=limit=0.84:attack=1:release=30:level=0", '-c:a', 'libvorbis', '-q:a', '4', $file) == 0 or die; unlink $tmp; $made++;
	} }

# --- Guns: own body, own pitch. small ones snap, big ones thump.
sub energy { my ($base, $p, $thump, $snap) = @_; return (clip("$base".(($take - 1) % 2 ? 1 : 0), $p, 0.8, len => 0.45), tone($thump * 3, $thump, 26, 0.55, len => 0.3, die => 16), hiss(0.045, $snap, fx => 'highpass=f=2500')); }
cue('shot_pulse_pistol', 3, 0.45, sub { energy('laserSmall', 1.05, 95, 0.35) });
cue('shot_ember_pistol', 3, 0.6, sub { energy('laserSmall', 0.8, 85, 0.3), clip('fire', 1.7, 0.4, from => 0.3, len => 0.5) });
cue('shot_arc_revolver', 3, 0.75, sub { clip('laserRetro2', 0.75, 0.6, len => 0.6), clip('zap', 0.9, 0.5, len => 0.4), tone(240, 55, 20, 0.9, len => 0.5, die => 9), hiss(0.06, 0.5) });
cue('shot_sunfire_revolver', 3, 0.85, sub { clip('laserRetro4', 0.7, 0.55, len => 0.6), clip('fire', 1.4, 0.6, from => 0.35, len => 0.7), tone(220, 50, 20, 0.9, len => 0.5, die => 9), hiss(0.06, 0.45) });
cue('shot_plasma_smg', 4, 0.28, sub { clip('laserSmall1', 1.3, 0.7, len => 0.24), tone(420, 130, 40, 0.5, len => 0.2, die => 24), hiss(0.03, 0.4) });
cue('shot_cinder_smg', 4, 0.32, sub { clip('laserSmall3', 1.05, 0.7, len => 0.26), tone(330, 105, 36, 0.55, len => 0.2, die => 22), hiss(0.09, 0.3, c => 'pink') });
cue('shot_wasp_smg', 4, 0.22, sub { clip('laserSmall1', 1.75, 0.55, len => 0.18), tone(620, 210, 46, 0.45, len => 0.16, die => 30, buzz => 0.6), hiss(0.02, 0.35) });
cue('shot_pulse_rifle', 4, 0.4, sub { clip('laserSmall4', 0.92, 0.7, len => 0.32), tone(300, 80, 30, 0.8, len => 0.28, die => 16), hiss(0.04, 0.5) });
cue('shot_burst_rifle', 3, 0.4, sub { clip('laserRetro0', 0.95, 0.6, len => 0.3), tone(270, 75, 30, 0.85, len => 0.28, die => 15), hiss(0.05, 0.5) });
cue('shot_ranger_carbine', 4, 0.42, sub { clip('laserSmall4', 0.72, 0.55, len => 0.34), clip('latch', 1.4, 0.3, len => 0.15), tone(260, 70, 30, 0.9, len => 0.3, die => 15), hiss(0.06, 0.6) });
cue('shot_tesla_carbine', 4, 0.42, sub { clip('zap', 1.35, 0.7, len => 0.3), clip('laserSmall0', 1.2, 0.4, len => 0.25), tone(300, 100, 30, 0.5, len => 0.24, die => 18) });
cue('shot_rime_rifle', 4, 0.45, sub { clip('laserSmall4', 1.35, 0.5, len => 0.3), clip('glass', 1.6, 0.35, from => 0.5, len => 0.35), tone(340, 90, 30, 0.6, len => 0.26, die => 17) });
cue('shot_helios_rifle', 3, 0.6, sub { clip('laserRetro4', 1.0, 0.6, len => 0.4), clip('fire', 1.9, 0.45, from => 0.3, len => 0.45), tone(280, 70, 26, 0.8, len => 0.35, die => 13), hiss(0.04, 0.4) });
cue('shot_bulwark_repeater', 4, 0.4, sub { clip('laserRetro0', 0.65, 0.5, len => 0.3), clip('impactMetal1', 0.8, 0.35, len => 0.2), tone(220, 58, 28, 1.0, len => 0.32, die => 13), hiss(0.06, 0.6, c => 'pink') });
cue('shot_vector_pistol', 3, 0.35, sub { energy('laserSmall', 1.45, 125, 0.4) });
cue('shot_siphon_pistol', 3, 0.55, sub { clip('laserSmall3', 0.65, 0.6, len => 0.45), tone(140, 520, 14, 0.4, len => 0.4, die => 8), tone(230, 80, 26, 0.5, len => 0.3, die => 14) });
cue('shot_scatter_cannon', 3, 0.9, sub { clip('laserLarge0', 1.0, 0.6, len => 0.6), clip('explosionCrunch0', 1.5, 0.6, len => 0.5), tone(200, 45, 18, 1.1, len => 0.6, die => 8), hiss(0.12, 0.7, c => 'pink') });
cue('shot_cryo_scatter', 3, 0.95, sub { clip('laserLarge2', 1.15, 0.5, len => 0.6), clip('ice', 1.4, 0.55, from => 0.45, len => 0.7), tone(210, 50, 18, 1.0, len => 0.5, die => 9), hiss(0.1, 0.5) });
cue('shot_drum_cannon', 3, 0.7, sub { clip('laserLarge0', 0.75, 0.55, len => 0.5), clip('clunk', 0.8, 0.4, len => 0.3), tone(180, 48, 20, 1.2, len => 0.5, die => 9), hiss(0.08, 0.5, c => 'pink') });
cue('shot_nova_launcher', 3, 1.1, sub { clip('laserLarge3', 0.8, 0.6, len => 0.8), clip('air', 0.7, 0.5, len => 0.5), tone(150, 38, 12, 1.2, len => 0.8, die => 6) });
cue('shot_glacier_launcher', 3, 1.1, sub { clip('laserLarge2', 0.8, 0.55, len => 0.8), clip('glass', 1.0, 0.45, from => 0.4, len => 0.8), clip('air', 0.8, 0.4, len => 0.5), tone(150, 42, 12, 1.0, len => 0.7, die => 7) });
cue('shot_hornet_launcher', 3, 0.7, sub { clip('thrusterFire1', 1.8, 0.6, len => 0.6), clip('air2', 1.3, 0.5, len => 0.4), tone(260, 70, 20, 0.7, len => 0.4, die => 10) });
cue('shot_rail_lance', 3, 1.3, sub { clip('laserLarge4', 1.0, 0.6, len => 0.9), clip('whip', 1.0, 0.7, len => 0.5), clip('elec', 1.5, 0.35, from => 0.4, len => 1.0), tone(160, 36, 12, 1.1, len => 0.8, die => 6) });
cue('shot_storm_lance', 3, 1.3, sub { clip('laserLarge4', 1.25, 0.5, len => 0.8), clip('weld', 0.9, 0.7, len => 0.9), clip('elec', 1.2, 0.5, from => 0.4, len => 1.0), tone(170, 40, 12, 0.9, len => 0.7, die => 7) });
cue('shot_longreach_rifle', 3, 1.2, sub { clip('whip', 0.8, 0.8, len => 0.6), clip('laserRetro2', 0.6, 0.4, len => 0.6), tone(190, 42, 14, 1.1, len => 0.8, die => 7), hiss(0.5, 0.25, c => 'pink', at => 0.05) });
cue('shot_arc_crossbow', 3, 0.7, sub { clip('snap', 1.1, 0.7, len => 0.3), clip('swing', 1.7, 0.4, from => 0.1, len => 0.4), clip('zap', 1.6, 0.35, len => 0.3), tone(300, 110, 22, 0.4, len => 0.3, die => 14) });

# --- Handling. cell: energy guns, shell: scatter guns, heavy: launchers, rail: lances and long rifles.
cue('reload_cell', 2, 1.0, sub { clip('let', 1.25, 0.6, len => 0.35), clip('snap', 1.1, 0.8, at => 0.42, len => 0.3), tone(300, 1100, 6, 0.18, at => 0.6, len => 0.35, die => 4) });
cue('reload_shell', 2, 1.0, sub { clip('latch', 1.0, 0.7, len => 0.3), clip('latch', 0.85, 0.7, at => 0.28, len => 0.3), clip('grab', 0.9, 0.8, at => 0.6, len => 0.35) });
cue('reload_heavy', 2, 1.1, sub { clip('air2', 0.8, 0.6, len => 0.5), clip('clunk', 0.75, 0.9, at => 0.5, len => 0.5), clip('switch', 0.8, 0.5, at => 0.72, len => 0.3) });
cue('reload_rail', 2, 1.1, sub { clip('switch', 1.0, 0.7, len => 0.35), clip('grab', 0.75, 0.6, at => 0.3, len => 0.4), clip('hum', 1.8, 0.35, at => 0.5, len => 0.6) });
cue('empty_cell', 2, 0.3, sub { clip('click', 1.0, 0.8, len => 0.17), tone(420, 180, 20, 0.3, len => 0.2, die => 16) });
cue('empty_shell', 2, 0.3, sub { clip('latch', 1.5, 0.9, len => 0.2) });
cue('empty_heavy', 2, 0.4, sub { clip('switch', 0.8, 0.9, len => 0.3) });
cue('empty_rail', 2, 0.4, sub { clip('click', 0.75, 0.8, len => 0.2), tone(200, 90, 14, 0.4, len => 0.3, die => 12) });
cue('hit_bolt', 4, 0.3, sub { clip('impactMetal'.$take, 1.25, 0.5, len => 0.22), hiss(0.07, 0.6), tone(500, 140, 36, 0.4, len => 0.2, die => 24) });
cue('hit_heavy', 3, 0.5, sub { clip('explosionCrunch'.$take, 1.8, 0.6, len => 0.35), clip('impactMetal0', 0.7, 0.5, len => 0.35), tone(240, 60, 26, 0.7, len => 0.3, die => 13) });
cue('hit_fire', 3, 0.55, sub { clip('fire', 2.0, 0.7, from => 0.3, len => 0.5), hiss(0.12, 0.4, c => 'pink') });
cue('hit_ice', 3, 0.55, sub { clip('ice', 1.7, 0.7, from => 0.7, len => 0.5), clip('glass', 1.9, 0.35, from => 0.6, len => 0.4) });
cue('hit_arc', 3, 0.4, sub { clip('short', 1.4, 0.7, len => 0.35), clip('zap', 1.7, 0.4, len => 0.25) });

# --- Blades.
cue('blade_on', 2, 0.9, sub { clip('hum', 1.6, 0.45, len => 0.8), clip('zap', 0.8, 0.45, len => 0.35), tone(70, 190, 9, 0.8, len => 0.8, die => 2.5, buzz => 0.8), hiss(0.2, 0.25, fx => 'highpass=f=1800') });
cue('blade_off', 2, 0.7, sub { tone(200, 45, 5, 0.9, len => 0.6, die => 5, buzz => 0.8), clip('down', 2.4, 0.35, len => 0.5), hiss(0.15, 0.15, fx => 'highpass=f=2000') });
cue('blade_swing', 4, 0.45, sub { tone(105, 165 + 12 * $take, 9, 0.8, len => 0.42, die => 4, buzz => 0.9, fx => 'afade=t=in:d=0.08'), hiss(0.3, 0.35, c => 'pink', fx => 'bandpass=f=900:w=700,afade=t=in:d=0.07') });
cue('blade_hit', 4, 0.6, sub { clip('weld', 1.2 + 0.1 * $take, 0.8, len => 0.45), clip('zap', 0.8, 0.5, len => 0.35), tone(210, 80, 18, 0.6, len => 0.35, die => 10, buzz => 0.7) });
cue('blade_turn', 4, 0.5, sub { clip('weld', 1.7, 0.6, len => 0.3), clip('impactMetal'.$take, 1.6, 0.4, len => 0.25), tone(900, 260, 22, 0.5, len => 0.3, die => 14) });
cue('swing_light', 3, 0.45, sub { hiss(0.28, 0.9, c => 'pink', fx => 'bandpass=f=1500:w=1200,afade=t=in:d=0.08'), clip('swing', 1.5, 0.3, from => 0.1, len => 0.35) });
cue('swing_heavy', 3, 0.6, sub { hiss(0.42, 1.0, c => 'pink', fx => 'bandpass=f=520:w=500,afade=t=in:d=0.13'), tone(90, 60, 6, 0.3, len => 0.4, die => 6, fx => 'afade=t=in:d=0.1') });
cue('hit_sharp', 3, 0.5, sub { clip('slice', 1.3, 0.6, from => 0.1, len => 0.4), clip('tap', 1.1, 0.5, len => 0.3), tone(200, 80, 24, 0.5, len => 0.25, die => 15) });
cue('hit_blunt', 3, 0.6, sub { clip('tap', 0.7, 0.6, len => 0.35), tone(170, 45, 18, 1.1, len => 0.45, die => 10), hiss(0.06, 0.4, c => 'pink') });

# --- Powers, grenades and shields.
cue('power_arc', 3, 0.5, sub { clip('short', 1.2, 0.8, len => 0.45), clip('weld', 1.5, 0.4, len => 0.3) });
cue('power_lightning', 3, 1.3, sub { clip('weldlong', 0.9, 0.7, from => 0.2 * $take, len => 0.9), clip('whip', 0.7, 0.7, len => 0.6), tone(130, 34, 9, 1.1, len => 1.1, die => 4) });
cue('power_grip', 2, 1.3, sub { tone(48, 95, 3, 1.0, len => 1.2, die => 1.6, buzz => 0.7, fx => 'tremolo=f=11:d=0.6'), clip('low1', 0.9, 0.4, len => 1.0) });
cue('power_push', 3, 0.9, sub { clip('low0', 1.3, 0.7, len => 0.7), tone(160, 38, 10, 1.1, len => 0.8, die => 5), hiss(0.45, 0.5, c => 'pink', fx => 'lowpass=f=1400') });
cue('power_pull', 3, 0.9, sub { tone(40, 190, 4, 0.9, len => 0.7, die => 1.5, fx => 'afade=t=in:d=0.35'), hiss(0.6, 0.6, c => 'pink', fx => 'areverse,lowpass=f=1800'), clip('low1', 1.5, 0.5, at => 0.55, len => 0.35) });
cue('power_wave', 3, 1.1, sub { clip('boom', 0.8, 0.6, len => 0.9), clip('low0', 1.0, 0.6, len => 0.9), tone(140, 36, 10, 1.0, len => 0.9, die => 5) });
cue('power_heal', 2, 1.3, sub { clip('spell', 1.1, 0.8, from => 0.2, len => 1.2), tone(520, 780, 5, 0.12, len => 0.9, die => 3) });
cue('power_buff', 2, 0.9, sub { clip('up', 1.7, 0.6, from => 0.3, len => 0.8), tone(180, 420, 7, 0.4, len => 0.7, die => 4) });
cue('power_dash', 3, 0.6, sub { clip('thrusterFire2', 1.4, 0.6, len => 0.5), hiss(0.4, 0.8, c => 'pink', fx => 'bandpass=f=1100:w=1100') });
cue('power_scan', 2, 1.2, sub { tone(1500, 700, 5, 0.6, len => 1.0, die => 4, fx => 'aecho=0.8:0.6:140|280:0.5|0.3') });
cue('power_mark', 2, 0.6, sub { tone(880, 880, 5, 0.6, len => 0.16, die => 12), tone(1320, 1320, 5, 0.6, len => 0.3, die => 9, at => 0.13) });
cue('power_beam', 2, 1.6, sub { clip('laserLarge1', 0.7, 0.7, len => 1.2), clip('low0', 0.9, 0.7, len => 1.3), tone(120, 32, 6, 1.0, len => 1.4, die => 3) });
cue('power_cyclone', 4, 0.6, sub { tone(110, 210, 8, 0.7, len => 0.5, die => 3, buzz => 0.9, fx => 'afade=t=in:d=0.08'), hiss(0.45, 0.6, c => 'pink', fx => 'bandpass=f=800:w=800,afade=t=in:d=0.1') });
cue('power_singularity', 1, 3.6, sub { tone(30, 62, 0.8, 1.0, len => 3.6, die => 0.25, buzz => 0.8, fx => 'tremolo=f=6:d=0.5'), clip('low1', 0.7, 0.5, len => 2.0) });
cue('power_supply', 2, 0.7, sub { clip('air', 1.5, 0.6, len => 0.35), tone(400, 700, 8, 0.25, at => 0.15, len => 0.4, die => 6) });
cue('throw', 3, 0.4, sub { hiss(0.3, 0.9, c => 'pink', fx => 'bandpass=f=900:w=800,afade=t=in:d=0.1'), clip('click', 1.2, 0.3, len => 0.15) });
cue('blast', 4, 1.4, sub { clip('explosionCrunch'.$take, 0.95, 0.7, len => 1.2), clip('boom', 0.7, 0.5, len => 1.1), tone(130, 32, 9, 1.2, len => 1.1, die => 4) });
cue('blast_ice', 3, 1.4, sub { clip('ice', 0.95, 0.8, from => 0.5, len => 1.2), clip('glass', 1.0, 0.5, from => 0.5, len => 1.1), tone(140, 40, 9, 0.8, len => 0.8, die => 6) });
cue('mine_arm', 2, 0.5, sub { clip('switch', 1.2, 0.6, len => 0.25), tone(1100, 1100, 5, 0.4, at => 0.2, len => 0.2, die => 14) });
cue('shield_hit', 4, 0.4, sub { tone(760 + 60 * $take, 340, 16, 0.7, len => 0.35, die => 11, buzz => 0.4), hiss(0.06, 0.4, fx => 'highpass=f=2500') });
cue('shield_break', 2, 1.1, sub { clip('glass', 0.9, 0.8, from => 0.5, len => 1.0), clip('short', 0.8, 0.5, len => 0.5), tone(500, 60, 8, 0.7, len => 0.8, die => 5, buzz => 0.5) });
cue('dome_up', 2, 1.3, sub { clip('hum', 1.1, 0.5, len => 1.2), tone(90, 330, 4, 0.6, len => 1.2, die => 2, buzz => 0.4) });
cue('sentry_up', 2, 1.0, sub { clip('air2', 1.0, 0.6, len => 0.5), clip('grab', 0.9, 0.7, at => 0.4, len => 0.4), clip('up', 2.2, 0.3, at => 0.5, len => 0.5) });
cue('sentry_shot', 4, 0.25, sub { clip('laserSmall2', 1.15, 0.7, len => 0.22), tone(400, 140, 38, 0.5, len => 0.2, die => 24) });
cue('rig_jump', 3, 0.45, sub { clip('thrusterFire0', 1.7, 0.6, len => 0.4), hiss(0.25, 0.6, c => 'pink', fx => 'bandpass=f=1300:w=1200') });

# --- The hum repeats without a seam: every pitch in it fits a whole number of times into four seconds.
if (index('blade_hum', $only) >= 0) {
	system('ffmpeg', '-v', 'error', '-y', '-f', 'lavfi', '-i', "aevalsrc='(0.42*sin(2*PI*92*t)+0.28*sin(2*PI*184.5*t)+0.16*sin(2*PI*276.25*t+0.6*sin(2*PI*2*t))+0.07*sin(2*PI*461*t))*(0.86+0.14*sin(2*PI*0.75*t))*0.45':d=4:s=44100", '-c:a', 'libvorbis', '-q:a', '4', "$out/blade_hum_1.ogg") == 0 or die; $made++;
}
print "made $made files in $out\n";
