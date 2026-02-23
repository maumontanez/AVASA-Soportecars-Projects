#!/usr/bin/perl
# @(#) $Header:   /usr/local/src/SHELL/raprtps-sample-logic.pl.v   1.1   Wed Apr 20 02:42:48 2011   sbn  $
use strict;
use warnings;

sub fmt_percent {
	my $amt = shift;
	my $negative = $amt < 0;
	$amt = sprintf '%.03f', abs($amt);
	$amt =~ s/0*$//;
	$amt =~ s/\.$//;
	return ($negative ? '-' : '') . $amt . '%';
}

sub fmt_money {
	my $amt = shift;
	$amt = 0 if not defined $amt;
	return sprintf '-$%.02f', - $amt if $amt < 0;
	return sprintf '$%.02f', $amt;
}

my %months = (
	'01'=>'JAN',
	'02'=>'FEB',
	'03'=>'MAR',
	'04'=>'APR',
	'05'=>'MAY',
	'06'=>'JUN',
	'07'=>'JUL',
	'08'=>'AUG',
	'09'=>'SEP',
	'10'=>'OCT',
	'11'=>'NOV',
	'12'=>'DEC',
);

sub fmt_date {
	my $date = shift;
	return '' unless $date;
	my ($day, $month, $year) = split /-/, $date;
	return "$day-$months{$month}-20$year";
}

sub fmt_time {
	my $time = shift;
	return '' unless $time;
	my ($hour, $min, $ampm);

	if (length($time) == 5) {
		($hour, $min, $ampm) = unpack "A2A2A1", $time;
		if ($ampm eq 'N') {
			$ampm = 'PM';
		} elsif ($ampm eq 'M') {
			$ampm = 'AM';
		} else {
			$ampm .= 'M';
		}
	} else {
		($hour, $min) = unpack "A2A2", $time;
		if ($hour == 0) {
			$hour = '12';
			$ampm = 'AM';
		} elsif ($hour == 12) {
			$ampm = 'PM';
		} elsif ($hour > 12) {
			$hour = sprintf '%02d', $hour - 12;
			$ampm = 'PM';
		} else {
			$ampm = 'AM';
		}
	}

	return "$hour:$min $ampm";
}

sub fmt_charge {
	$_ = shift;
	my $data = shift;
	my $time = shift;
	my %line;
	my @lines;
	my $week_lit1 =
		($data->{'rules_period_max_days'}) ?
		"1 - $data->{'rules_period_max_days'} DAYS" : "WEEKS   / SEMANAL";
	my $week_lit2 =
		($data->{'rules_period_max_days'}) ?
		"$data->{'rules_period_max_days'} DAYS" : "WEEK";
	my $xday_lit1 =
		($data->{'rules_in_end'} eq $data->{'rules_out_start'}) ?
		"EX DAYS / DIA EXTRA " : "WEEKEND";
	my $xday_lit2 =
		($data->{'rules_in_end'} eq $data->{'rules_out_start'}) ?
		"EX DAY" : "WEEKEND";
	my @time_breakdowns = (
		["HOURS   / HORAS",     "hourly_rate",  "hours",        " / HOUR"],
		["DAYS      / DIAS",      "primary_rate", "primary_days", " / DAY"],
		[$week_lit1,  "weekly_rate",  "weeks",        " / $week_lit2"],
		["MONTHS / MENSUAL ",    "monthly_rate", "months",       " / MONTH"],
		[$xday_lit1,  "xday_rate",    "xdays",        " / $xday_lit2"],
	);
	

	if (defined $time) {
		my $rate = $_->{$time->[1]} + 0;
		my $qty = $_->{$time->[2]} + 0;
		if ($_->{type} eq 'R') {
			$line{description} = $time->[0];
		} else {
			$line{description} = ($_->{long_desc} || $_->{desc} || $_->{opt_code});
			$line{description} .= $time->[3];
		}
		$line{rate} = fmt_money($rate);
		if (($_->{inclusive} eq 'N') and ($_->{ghost} eq 'N')) {
			$line{quantity} = $qty ? 'X ' . ($qty * $_->{object_qty}): '';
			$line{charge} = $qty ? fmt_money($rate * $qty * $_->{object_qty}): '';
		} else {
			$line{quantity} = '';
			$line{charge} = '';
		}		
		@lines = (\%line);
	} elsif ($_->{type} eq 'X') {
		$line{description} = ($_->{long_desc} || $_->{desc} || $_->{opt_code});
		if ($_->{primary_rate} != 0) {
			$line{rate} = fmt_percent($_->{primary_rate});
			$line{quantity} = 'X 1';
		} else {
			$line{rate} = fmt_money($_->{charge});
			$line{quantity} = 'X 1';
		}
		$line{charge} = fmt_money($_->{charge});
		@lines = (\%line);
	} elsif ($_->{type} eq 'A') {
		$line{description} = ($_->{long_desc} || $_->{desc} || $_->{opt_code});
		$line{rate} = fmt_money($_->{charge});
		$line{quantity} = 'X 1';
		$line{charge} = fmt_money($_->{charge});
		@lines = (\%line);
	} elsif ($_->{type} eq 'R') {
		# Time Charges
		if (($data->{ra_is_open} eq 'Y') and ($data->{ra_is_wholesale} eq 'Y') and ($_->{is_retail} eq 'Y') and ($_->{xday_rate} + 0)) {
			push @lines, fmt_charge($_, $data,
				[$xday_lit1,  "xday_rate", "xdays", " / $xday_lit2"]
			);
		} else {
			foreach my $time (@time_breakdowns) {
				if ($_->{$time->[1]} + 0) {
					push @lines, fmt_charge($_, $data, $time);
				}
			}
		}
	} elsif ($_->{type} eq 'F') {
		# Fuel charges
		$line{description} = ($_->{long_desc} || $_->{desc} || $_->{opt_code});
		$line{description} .= " / LITRE"
			if ($data->{ra3_fuel_edit_flag} ne "Y");
		if ($_->{charge} < 0) {
			$line{quantity} = '';
			$line{rate} = '';
		} else {
			$line{quantity} = sprintf(' X %.02f', $_->{charge} / $_->{primary_rate});
			$line{rate} = fmt_money($_->{primary_rate});
		}
		$line{charge} = fmt_money($_->{charge});
		@lines = (\%line);
	} elsif ($_->{type} eq 'D') {
		next if ($_->{charge} eq '0.00');
		# Print Drop Charge only if it is not 0.00
		$line{description} = ($_->{long_desc} || $_->{desc} || $_->{opt_code});
		$line{rate} = '';
		$line{quantity} = '';
		$line{charge} = fmt_money($_->{charge});
		@lines = (\%line);
	} elsif ($_->{type} eq 'K') {
		# Mileage charges
		next unless ($_->{charge});
		$line{rate} = fmt_money($_->{primary_rate});
		if ($data->{ra_is_closed} eq 'Y') {
			$line{description} = ($_->{long_desc} || $_->{desc} || $_->{opt_code});
			$line{quantity} = 'X ' . $_->{primary_days};
			$line{charge} = fmt_money($_->{charge});
		} else {
			$line{description} = 'EXCESS KMs';
			$line{quantity} = '';
			$line{charge} = '';
		}
		@lines = (\%line);
	} elsif ($_->{type} eq 'f') {
		# GST
		$line{description} = ($_->{long_desc} || $_->{desc} || $_->{opt_code} || '');
		$line{description} .= ' @ ' . fmt_percent($_->{primary_rate});
		$line{description} .= ' (' . ($_->{resp_party} || '') . ')';
		$line{rate} = '';
		$line{quantity} = '';
		$line{charge} = fmt_money($_->{charge});
		@lines = (\%line);
	} elsif ($_->{calc_meth} eq 'P') {
		# Percentages
		$line{description} = ($_->{long_desc} || $_->{desc} || $_->{opt_code});
		$line{description} .= ' @ ' . fmt_percent($_->{primary_rate});
		$line{rate} = '';
		$line{quantity} = '';
		$line{charge} = fmt_money($_->{charge});
		@lines = (\%line);
	} elsif ($_->{calc_meth} eq 'X') {
                # Credit Card fee Logic (FFFEE)
                $line{description} = ($_->{long_desc} || $_->{desc} || $_->{opt_code} || '');
                $line{description} .= ' @ ' . fmt_percent($_->{primary_rate});
                $line{rate} = '';
                $line{quantity} = '';
                $line{charge} = fmt_money($_->{charge});
                @lines = (\%line);
	} elsif ($_->{calc_meth} eq 'D') {
		# Daily
		foreach my $time (@time_breakdowns) {
			next unless ($_->{$time->[1]} + 0); # must have a rate
			next if ($data->{ra_is_closed} eq 'Y')
				and (0 == ($_->{$time->[2]} + 0));
			if ($_->{$time->[1]} + 0) {
				push @lines, fmt_charge($_, $data, $time);
			}
		}
	} else {
		# Others (treat as flat fee)
		$line{description} = ($_->{long_desc} || $_->{desc} || $_->{opt_code});
		$line{rate} = fmt_money($_->{primary_rate});
		$line{quantity} = 'X ' . $_->{object_qty};
		$line{charge} = fmt_money($_->{charge});
		@lines = (\%line);
	}

	return @lines;
}

sub after_prolog {
	# This routine is called after the -prolog.ps file has been
	# printed, but just before we output all of the postscript
	# /name(value)def statements.
 	#
	# This is the best place to add data you wish output (You can also
        # change and/or delete data but, why would you want to?).
	#
	# You probably want to create new variables that will be output
	# as part of the defs.  For example, you might want to read all of
	# the ws-racharge-records where the option code begins with "TI"
	# and output the total of all those.

	my $data = shift;

	foreach my $name ("Debug.ps", "Common.ps", "Columns.ps", "Paragraph.ps", "InputBoxes.ps", "Checkbox.ps", "EPSF.ps", "HertzLogo.eps", "htzcan-car-wire.ps", "raprtps-AVASA-Common.ps", "Firefly-disfruta.eps", "holograma.eps", "logo-dollar.eps", "goldplusrewards_logo.eps", "thrifty-logo.eps", "HDI-logo.eps","Hertz-logo.eps","avasa-logo.eps","facturacion.eps","totalplay_qr.eps" ) {
		if (open(PS, "<", "SHELL/" . $name)) {
			print <PS>;
			close PS;
		} elsif (open(PS, "<", "ps/" . $name)) {
			print <PS>;
			close PS;
		} else {
			print "% Unable to find $name in SHELL/ or in ps/\n";
			warn "Unable to find $name in SHELL/ or in ps/";
		}
	}

	print "/barcode{\n";
	system 'barcode', '-b', $data->{ra_number}, '-g', '140x33', '-E', '-n', '-u', 'pt', '-e', 'code39', '-c';
	print "}def\n";

	print "%%EndProlog\n";

	$data->{ra_date_out} = fmt_date($data->{ra_date_out});
	$data->{ra_date_in} = fmt_date($data->{ra_date_in});
	$data->{ra_time_out} = fmt_time($data->{ra_time_out});
	$data->{ra_time_in} = fmt_time($data->{ra_time_in});

	$data->{total_miles} = $data->{ra_odom_in} - $data->{ra_odom_out} + $data->{ra_exch_mileage};

	if ($data->{ra_cvg_declined} eq 'Y') {
		$data->{ldw_status} = 'DECLINED';
	} elsif ($data->{ra_cvg_sold} eq 'Y') {
		$data->{ldw_status} = 'ACCEPTED';
	} elsif ($data->{ra_cvg_included} eq 'Y') {
		$data->{ldw_status} = 'INCLUDED';
	} else {
		$data->{ldw_status} = '';
	}
	if ($data->{ra_cvg_resp} eq '99999999') {
		$data->{ldw_resp} = 'FULL VALUE';
	} elsif ($data->{ra_cvg_resp} eq '') {
		$data->{ldw_resp} = '$0.00';
	} else {
		$data->{ldw_resp} = '$' . $data->{ra_cvg_resp} . '.00';
	}
	if ($data->{ra_prepaid_fuel} eq 'Y') {
		$data->{fpo_status} = 'ACCEPTED';
	} elsif ($data->{ra_prepaid_fuel} eq 'N') {
		$data->{fpo_status} = 'DECLINED';
	} elsif ($data->{ra_prepaid_fuel} eq '') {
		$data->{fpo_status} = 'DECLINED';
	} else {
		$data->{fpo_status} = '';
	}

	$data->{ra_note_50} = '' unless defined $data->{ra_note_50};
	$data->{ra_note_51} = '' unless defined $data->{ra_note_51};
        $data->{ra_note_9} = '' unless defined $data->{ra_note_9};
	$data->{cust_note_8} = '' unless defined $data->{cust_note_8};
	$data->{bill_to_note_8} = '' unless defined $data->{bill_to_note_8};

	$data->{deppays} = [];
	map {
		$_ =~ /^dep_(\w+)_(\d+)$/;
		$data->{$_} = fmt_date($data->{$_}) if $1 eq 'date';
		$data->{$_} = fmt_date($data->{$_}) if $1 eq 'fop_expire_date';
		$data->{$_} = fmt_time($data->{$_}) if $1 eq 'time';
		$data->{$_} += 0 if $1 eq 'auth_amt';
		$data->{deppays}->[$2 - 1]->{$1} = $data->{$_};
		$data->{deppays}->[$2 - 1]->{fmt_amt} = fmt_money($data->{$_}) if $1 eq 'amt';
		delete $data->{$_};
	} grep /^dep_\w+_\d+/, keys %{$data};

	$data->{auths} = [ grep { $_->{type} eq 'A'} @{$data->{deppays}} ];

	$data->{deposits} = [ grep {
		$_->{type} eq 'D' and $_->{amt} != 0 } @{$data->{deppays}} ];

	$data->{payments} = [ grep {
		$_->{type} eq 'P' and $_->{amt} > 0 } @{$data->{deppays}} ];

	$data->{refunds} = [ grep {
		$_->{type} eq 'P' and $_->{amt} < 0 } @{$data->{deppays}} ];

	foreach $_ (@{$data->{auths}}) {
		$data->{total_auths} += $_->{amt};
	}

	foreach $_ (@{$data->{deposits}}) {
		$data->{total_deposits} -= $_->{amt};
		$data->{total_atn} += $_->{amt};
	}

	foreach $_ (@{$data->{payments}}) {
		$data->{total_payments} -= $_->{amt};
		$data->{total_atn} += $_->{amt};
	}

	foreach $_ (@{$data->{refunds}}) {
		$data->{total_refunds} -= $_->{amt};
		$data->{total_atn} -= $_->{amt};
	}

	$data->{addl_drivers} = [];
	map {
		$_ =~ /^ws_drv_(\w+)_(\d+)$/;
		$data->{addl_drivers}->[$2 - 1]->{$1} = $data->{$_};
		delete $data->{$_};
	} grep /^ws_drv_\w+_\d+$/, keys %{$data};

	# put into num_addl_drivers the number of items in addl_drivers.
	$data->{num_addl_drivers} = scalar @{$data->{addl_drivers}};

	$data->{charges} = [];
	map {
		$_ =~ /^ws_rachrg_(\w+)_(\d+)$/;
		$data->{charges}->[$2 - 1]->{$1} = $data->{$_};
		delete $data->{$_};
	} grep /^ws_rachrg_\w+_\d+$/, keys %{$data};

	# Gather Miles information
	my @mile_chgs = ();
	$data->{mile_chgs} = \@mile_chgs;
	$data->{miles_charged} = 0;
	foreach $_ (@{$data->{charges}}) {
		next unless $_->{type} eq 'K'; # not miles -- skip it
		next unless $_->{cancelled} eq 'N';
		next unless $_->{purge} eq 'N';
		next unless $_->{is_voided} eq 'N';
		next unless $_->{is_deleted} eq 'N';
		next unless $_->{primary_rate} != 0;
		$data->{miles_charged} += $_->{primary_days};
		$data->{total} += $_->{charge};
		push @mile_chgs, fmt_charge($_, $data);
	}

	$data->{miles_allowed} = $data->{total_miles} - $data->{miles_charged};

	$data->{charges} = [ grep {
		$_->{object_qty} != 0		# only non-zero quantity
		and $_->{cancelled} eq 'N'	# not cancelled
		and $_->{purge} eq 'N'		# not purged
		and $_->{is_voided} eq 'N'	# not voided
		and $_->{is_deleted} eq 'N'	# not deleted
		and (
			($_->{charge} != 0
				and not (($data->{ra_is_wholesale} eq 'Y')
				and ($data->{ra_is_open} eq 'Y')))
			or ($_->{charge} != 0 and $_->{type} ne 'R')
			or (
	                       ($data->{ra_is_wholesale} eq 'Y')
				and ($data->{ra_is_open} eq 'Y')
				and $_->{is_retail} eq 'Y'
				and $_->{type} eq 'R'
			)
		)
	} @{$data->{charges}} ];

	my @time_chgs = ();
	$data->{time_chgs} = \@time_chgs;
	# Time
	foreach $_ (@{$data->{charges}}) {
		next unless $_->{type} eq 'R';
                next unless $_->{inclusive} eq 'N';
                next unless $_->{ghost} eq 'N';
                next unless $_->{rec_type} ne 'V';
                next unless $_->{vch_fop} eq '';
                $data->{total} += $_->{charge};
                push @time_chgs, fmt_charge($_, $data);
	}
	
	# Adjustments, Promos, Discounts
	# 4168 acct (DISCOUNT) descuento de la tarifa,
        # lo ignora porque '{rec_type} eq 'V'es un descuento sobre el valor del voucher.
	# Incident Entry 'ATN' se pone en esta logica. ver nota...

	my @adj_chgs = ();
	$data->{adj_chgs} = \@adj_chgs;
	foreach $_ (@{$data->{charges}}) {
		if($_->{acct} eq '4168') {
                  next unless ($_->{rec_type} eq '');
                }
		next unless ($_->{type} eq 'A' or $_->{type} eq 'P' or $_->{type} eq 'X' or $_->{type} eq 'J');#Type eq 'J' refers ATN ajustment. This "discount"looks to be applied only at close. 
		$data->{total} += $_->{charge};
		push @adj_chgs, fmt_charge($_, $data);
	}

	# Drop Charges
	foreach $_ (@{$data->{charges}}) {
		next unless ($_->{type} eq 'D');
		next unless ($_->{inclusive} eq 'N');
		next unless ($_->{ghost} eq 'N');
		next unless ($_->{rec_type} ne 'V');
		next unless ($_->{vch_fop} eq '');
		$data->{total} += $_->{charge};
		push @adj_chgs, fmt_charge($_, $data);
	}

	# Upsell
	foreach $_ (@{$data->{charges}}) {
		next unless ($_->{type} eq 'U');
		$data->{total} += $_->{charge};
		push @adj_chgs, fmt_charge($_, $data);
	}

	$data->{time_and_mileage} = $data->{total};

	$data->{cvg2_status} = 'N';
	foreach $_ (@{$data->{charges}}) {
		next unless ($_->{type} eq 'C');
		next unless ($_->{opt_code} eq 'CVG2');
		next unless ($_->{is_retail} eq 'Y');
		next if ($_->{ghost} eq 'Y');
		$data->{cvg2_status} = ($_->{inclusive} eq 'Y') ? 'I' : 'Y';
		last;
	}

	$data->{cvg3_status} = 'N';
	foreach $_ (@{$data->{charges}}) {
		next unless ($_->{type} eq 'C');
		next unless ($_->{opt_code} eq 'CVG3');
		next unless ($_->{is_retail} eq 'Y');
		next if ($_->{ghost} eq 'Y');
		$data->{cvg3_status} = ($_->{inclusive} eq 'Y') ? 'I' : 'Y';
		last;
	}

	$data->{cvg4_status} = 'N';
	foreach $_ (@{$data->{charges}}) {
		next unless ($_->{type} eq 'C');
		next unless ($_->{opt_code} eq 'CVG4');
		next unless ($_->{is_retail} eq 'Y');
		next if ($_->{ghost} eq 'Y');
		$data->{cvg4_status} = ($_->{inclusive} eq 'Y') ? 'I' : 'Y';
		last;
	}

	$data->{pra_status} = 'N';
        foreach $_ (@{$data->{charges}}) {
                next unless ($_->{type} eq 'C');
                next unless ($_->{opt_code} eq 'PRA');
                next unless ($_->{is_retail} eq 'Y');
                next if ($_->{ghost} eq 'Y');
                $data->{pra_status} = ($_->{inclusive} eq 'Y') ? 'I' : 'Y';
                last;
        }
       
        $data->{toll_status} = 'N';
        foreach $_ (@{$data->{charges}}) {
                next unless ($_->{type} eq 'O');
                next unless ($_->{opt_code} eq 'TOLL');
                next unless ($_->{is_retail} eq 'Y');
                next if ($_->{is_ghost} eq 'Y');
                $data->{toll_status} = ($_->{inclusive} eq 'Y') ? 'I' : 'Y';
                last;
        }
	# Coverages, LDW and others
	my @cvg_chgs = ();
	$data->{cvg_chgs} = \@cvg_chgs;
	foreach $_ (@{$data->{charges}}) {
		next unless ($_->{type} eq 'L');
		next unless ($_->{inclusive} eq 'N');
		next unless ($_->{ghost} eq 'N');
		next unless ($_->{vch_fop} eq '');
		$data->{total} += $_->{charge};
		push @cvg_chgs, fmt_charge($_, $data);
	}
	foreach $_ (@{$data->{charges}}) {
		next unless ($_->{type} eq 'C');
		next unless ($_->{inclusive} eq 'N');
		next unless ($_->{ghost} eq 'N');
		next unless ($_->{vch_fop} eq '');
		$data->{total} += $_->{charge};
		push @cvg_chgs, fmt_charge($_, $data);
	}

	# Fuel
	my @fuel_chgs = ();
	$data->{fuel_chgs} = \@fuel_chgs;
	foreach $_ (@{$data->{charges}}) {
		next unless ($_->{type} eq 'F');
		$data->{total} += $_->{charge};
		if (($data->{ra_is_closed} eq 'Y') or ($_->{charge} != 0)) {
			push @fuel_chgs, fmt_charge($_, $data);
		}
	}

	# Atn refounds over net charges
        $data->{atn} = 'N';
        foreach $_ (@{$data->{charges}}) {
                next unless ($_->{type} eq 'J');
                if ($_->{type} eq 'J') {
                        $data->{atn} = 'Y'; 
                }
        }

	# Other options
	my @addl_chgs = ();
	$data->{addl_chgs} = \@addl_chgs;
	foreach $_ (@{$data->{charges}}) {
		next unless ($_->{type} eq 'O' or $_->{type} eq 'M');
		next unless ($_->{opt_code} ne 'FFFEE');
		next unless ($_->{inclusive} eq 'N');
        next unless ($_->{ghost} eq 'N');
		next unless ($_->{vch_fop} eq '');
		$data->{total} += $_->{charge};
		push @addl_chgs, fmt_charge($_, $data);
	}

	$data->{subtotal} = $data->{total};

	# Taxes
	my @tax_chgs = ();
	$data->{tax_chgs} = \@tax_chgs;
	foreach $_ (@{$data->{charges}}) {
		next unless ($_->{type} eq 'T'); # (IVA)
		next unless ($_->{inclusive} eq 'N');
		next unless ($_->{ghost} eq 'N');
		next unless ($_->{rec_type} ne 'V'); #Se omite porque se le cobrara a la agencia
		next unless ($_->{vch_fop} eq ''); 
		$data->{total} += $_->{charge};
		push @tax_chgs, fmt_charge($_, $data);
	}
	foreach $_ (@{$data->{charges}}) {
		next unless ($_->{type} eq 't'); # (TAXES)
		next unless ($_->{inclusive} eq 'N');
		next unless ($_->{ghost} eq 'N');
		next unless ($_->{resp_party} ne 'INSAXA');
		next unless ($_->{rec_type} ne 'V');
		next unless ($_->{vch_fop} eq '');
		$data->{total} += $_->{charge};
		push @tax_chgs, fmt_charge($_, $data);
	}
	foreach $_ (@{$data->{charges}}) {
		next unless ($_->{type} eq 'f'); # (GST)
		next unless ($_->{inclusive} eq 'N');
		next unless ($_->{ghost} eq 'N');
		$data->{total} += $_->{charge};
		push @tax_chgs, fmt_charge($_, $data);
	}
        foreach $_ (@{$data->{charges}}) {
                next unless ($_->{type} eq 'O'); # (T.FEE)
                next unless ($_->{inclusive} eq 'N');
                next unless ($_->{ghost} eq 'N');
		next unless ($_->{calc_meth} eq 'X'or $_->{calc_meth} eq 'P');
		next unless ($_->{opt_code} ne 'FPFEE');
                $data->{total} += $_->{charge};
                push @tax_chgs, fmt_charge($_, $data);
        }

	if ($data->{ra_is_insurance} eq 'Y') {
		$data->{vchval_rev_amt} *= -1;  ##NOTICE -- I'm changing the sign here
	}

	$data->{balance} =
		($data->{total} || 0) * 100
		+ ($data->{total_deposits} || 0) * 100
		+ ($data->{total_payments} || 0) * 100
		+ ($data->{total_refunds} || 0) * 100;
	$data->{balance} /= 100;

	$data->{has_balance} = $data->{balance} ? 'Y' : 'N';
	$data->{total_auths} = fmt_money($data->{total_auths} || 0);
        #$date->{total_deposits_amt} = ($data->{total_deposits} || 0)
	$data->{total_deposits} = fmt_money($data->{total_deposits} || 0);
        $data->{total_refunds} = fmt_money($data->{total_refunds} || 0);
	$data->{time_and_mileage} = fmt_money($data->{time_and_mileage});
	$data->{subtotal} = fmt_money($data->{subtotal});
        $data->{total_amt} =($data->{total}); #Variable creada para imprimir total sin simbolo de "$"
	$data->{total} = fmt_money($data->{total});
	$data->{balance} = fmt_money($data->{balance});

	if (($data->{ra_is_closed} eq 'Y') or $data->{total_payments}) {
		$data->{total_payments} = fmt_money($data->{total_payments} || 0);
	} else {
		$data->{total_payments} = '';
	}

	if (($data->{ra_is_insurance} eq 'Y') and ($data->{vchval_rev_amt} != 0)) {
		$data->{vchval_rev_amt} = fmt_money($data->{vchval_rev_amt});
	} else {
		$data->{vchval_rev_amt} = '';
	}

	$data->{exchanges} = [];
	map {
		$_ =~ /^exch_(\w+)_(\d+)$/;
		$data->{exchanges}->[$2 - 1]->{$1} = $data->{$_};
		delete $data->{$_};
	} grep /^exch_\w+_\d+$/, keys %{$data};

	$data->{price_per_gallon} = fmt_money($data->{wcg_price_per_gallon});
}

sub before_final {
	# This routine will be called after all of the defs have been output
	# but just before the -final.ps file is printed.  You can print from
	# here.
	my $data = shift;
	print "% in sample before_final routine\n";
}

sub after_final {
	# This routine will be called after everything else has been printed;
	# this is your final chance to output something!  You can print from
	# here.
	my $data = shift;
	print "% in sample after_final routine\n";
}

1;