@if "%DEBUG%" == "" @echo off
@rem ##########################################################################
@rem #  Gradle startup script for Windows
@rem ##########################################################################

if "%OS%"=="Windows_NT" setlocal

set DIRNAME=%~dp0
if "%DIRNAME%"=="" set DIRNAME=.
set APP_BASE_NAME=%~n0
set APP_HOME=%DIRNAME%

for %%i in ("%APP_HOME%") do set APP_HOME=%%~fi

set DEFAULT_JVM_OPTS=

set JAVACMD=
if "%JAVA_HOME%" == "" goto gnu-env
set JAVACMD=%JAVA_HOME%\bin\java.exe
if exist "%JAVACMD%" goto gnu-env
echo ERROR: JAVA_HOME is set to an invalid directory: %JAVA_HOME%
goto fail

:gnu-env
if "%JAVACMD%" == "" set JAVACMD=java

"%JAVACMD%" %DEFAULT_JVM_OPTS% -classpath "%APP_HOME%\gradle\wrapper\gradle-wrapper.jar" org.gradle.wrapper.GradleWrapperMain %*

if %ERRORLEVEL% equ 0 exit /b 0
goto fail

:fail
exit /b 1
