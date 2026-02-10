#!/usr/bin/bash

ID=YOUR_SP_ADMIN_ID
PA=YOUR_SP_ADMIN_PASSWORD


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

TMPFILE_FS_TSM=$(make_temp_file) || exit 1

for arg in "$@"; do
    echo $arg >> $TMPFILE
done


dsmadmc -id=$ID -pa=$PA -comma -dataonly=yes "select * from  dbspace" | awk -F ',' '{ print $2}' > $TMPFILE_FS_TSM
dsmadmc -id=$ID -pa=$PA -comma -dataonly=yes "select * from LOG" | awk -F ',' '{ print $1}' >> $TMPFILE_FS_TSM
dsmadmc -id=$ID -pa=$PA -comma -dataonly=yes "select * from LOG" | awk -F ',' '{ print $8}' >> $TMPFILE_FS_TSM
dsmadmc -id=$ID -pa=$PA -dataonly=yes -comma "select * from STGPOOL_DIRS" | awk -F ',' '{print $2}' >> $TMPFILE_FS_TSM
for i in $(dsmadmc -id=$ID -pa=$PA -dataonly=yes -comma "select * from VOLHISTORY" | awk -F ',' '{print $8}') ;do dirname $i ;done | sort -u >> $TMPFILE_FS_TSM


su - tsminst1 -c "db2 connect to TSMDB1"

su - tsminst1 -c "db2 FLUSH BUFFERPOOLS ALL"

su - tsminst1 -c "db2 set write suspend for db"


for i in $(cat $TMPFILE_FS_TSM)
do echo $i

chfs -a freeze=60 $i
echo $i frozen
done


rm $TMPFILE_FS_TSM

