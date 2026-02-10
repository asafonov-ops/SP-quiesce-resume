#!/usr/bin/bash

# A portable, secure make_temp_file-like routine for a file.
# Usage:
#   tmp_file=$(make_temp_file) || exit 1
#   echo "Using temporary file: $tmp_file"
#   # Use the file
#   echo "some data" > "$tmp_file"
#   # Clean up on exit
#   trap 'rm -f -- "$tmp_file"' EXIT

make_temp_file() {
    local tmpdir="${TMPDIR:-/tmp}"
    local template="${tmpdir}/mytemp.$$.XXXXXXXX"
    local filename

    # Use umask to ensure restrictive permissions on creation
    local old_umask
    old_umask=$(umask)
    umask 0177

    # Loop to find a unique filename
    for i in {1..100}; do
        # Create a unique name with random suffix
        filename=$(printf "%s%d" "$template" "$RANDOM")
        # Attempt to create the file exclusively (atomic operation)
        if ( set -o noclobber; > "$filename" ) 2> /dev/null; then
            echo "$filename"
            umask "$old_umask"
            return 0
        fi
    done

    umask "$old_umask"
    return 1 # Failed to create a unique file
}

TMPFILE=$(make_temp_file) || exit 1
TMPFILE_SORTED=$(make_temp_file) || exit 1
TMPFILE_DISK=$(make_temp_file) || exit 1
TMPFILE_FS_TSM=$(make_temp_file) || exit 1
TMPFILE_LV_TSM=$(make_temp_file) || exit 1
TMPFILE_VG_TSM=$(make_temp_file) || exit 1
TMPFILE_DISK_REQUIRED=$(make_temp_file) || exit 1
TMPFILE_HDISK_TSM=$(make_temp_file) || exit 1

for arg in "$@"; do
    echo $arg >> $TMPFILE
done

sort $TMPFILE > $TMPFILE_SORTED

> $TMPFILE_LV_TSM

lspv -u | grep -f $TMPFILE_SORTED | grep -v -w rootvg | awk '{ print $1}'> $TMPFILE_HDISK_TSM 

lspv | grep -f $TMPFILE_HDISK_TSM | awk '{ print $3}' | sort -u >$TMPFILE_VG_TSM

for i in $(cat $TMPFILE_VG_TSM) ; do lsvg -l $i | grep -v "LV NAME" | grep -v "N/A" | grep -v $i | awk '{ print $7}' ; done > $TMPFILE_FS_TSM

for j in $(cat $TMPFILE_FS_TSM) ; do echo $j ; chfs -a freeze=0 $j ; echo $j thawed ; done


rm $TMPFILE
rm $TMPFILE_SORTED
rm $TMPFILE_DISK
rm $TMPFILE_FS_TSM
rm $TMPFILE_LV_TSM
rm $TMPFILE_VG_TSM
rm $TMPFILE_DISK_REQUIRED
rm $TMPFILE_HDISK_TSM

su - tsminst1 -c "db2 connect to TSMDB1"

su - tsminst1 -c "db2 set write resume for db"

exit

