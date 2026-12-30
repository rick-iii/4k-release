export RICKIII_HOME=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
export RICKIII_RTL=$( cd -- "${RICKIII_HOME}"/rtl/ &> /dev/null && pwd) 
echo "RICKIII_HOME is : ${RICKIII_HOME}"
echo "RICKIII_RTL is : ${RICKIII_RTL}"
export PATH=$RICKIII_HOME/bin:$PATH

