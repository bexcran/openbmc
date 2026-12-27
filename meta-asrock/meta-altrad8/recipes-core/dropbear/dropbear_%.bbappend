# Nothing on the BMC reads lastlog, and /var/log/lastlog doesn't exist
EXTRA_OECONF += "--disable-lastlog"
