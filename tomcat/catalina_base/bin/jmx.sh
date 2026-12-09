# a script to output the jmx port for the current server
# used in 'setenv.sh'
# but it can also be used by administrators (using oc rsh) to easily find out the needed ports.

# JMX
if [ -z "$JMX_PORT" ]; then
   JMX_PORT=3000
fi
# Since it is hard, if not impossible, to tunnel jmx to different ports on localhost, it is handier if different environment have different port numbers
echo $POD_NAMESPACE | grep -q -E "acc$"
if [ "$?" -eq "0"  ] ; then
  JMX_PORT=$((JMX_PORT + 100))
fi
echo $POD_NAMESPACE | grep -q -E "test$"
if [ "$?" -eq "0"  ] ; then
  JMX_PORT=$((JMX_PORT + 200))
fi

POD_NAME=${POD_NAME:-$(hostname)}
POD_NUMBER=${POD_NAME##*-}
# outside kubernetes (e.g. plain docker, where the hostname is the container id) there may be no pod number
case "$POD_NUMBER" in
  ''|*[!0-9]*) POD_NUMBER=0 ;;
esac
JMX_PORT=$((JMX_PORT + POD_NUMBER))
echo $JMX_PORT
