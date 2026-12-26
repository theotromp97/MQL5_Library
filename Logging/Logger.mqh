//+------------------------------------------------------------------+
//|                                                       Logger.mqh |
//|                                                             Theo |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Theo"
#property link      "https://www.mql5.com"
#property version   "1.00"

#ifndef MQL5_LIBRARY_LOGGER_MQH
#define MQL5_LIBRARY_LOGGER_MQH

//+------------------------------------------------------------------+
//| Types                                                            |
//+------------------------------------------------------------------+
enum LogLevel
  {
   LogLevel_Error = 0,
   LogLevel_Warn  = 1,
   LogLevel_Info  = 2,
   LogLevel_Debug = 3
  };

enum LogMode
  {
   LogMode_Full    = 0,
   LogMode_Summary = 1
  };

//+------------------------------------------------------------------+
//| Helpers                                                          |
//+------------------------------------------------------------------+
string LoggerLevelToString(LogLevel level)
  {
   switch(level)
     {
      case LogLevel_Error: return "error";
      case LogLevel_Warn:  return "warn";
      case LogLevel_Info:  return "info";
      case LogLevel_Debug: return "debug";
     }
   return "info";
  }

string LoggerLevelToLabel(LogLevel level)
  {
   string s = LoggerLevelToString(level);
   StringToUpper(s);
   return s;
  }

string LoggerEscapeJson(string value)
  {
   StringReplace(value, "\\", "\\\\");
   StringReplace(value, "\"", "\\\"");
   StringReplace(value, "\r", "\\r");
   StringReplace(value, "\n", "\\n");
   StringReplace(value, "\t", "\\t");
   return value;
  }

string LoggerJsonString(string value)
  {
   return "\"" + LoggerEscapeJson(value) + "\"";
  }

string LoggerQuoteHuman(string value)
  {
   if(value == "")
      return "\"\"";
   StringReplace(value, "\r", "\\r");
   StringReplace(value, "\n", "\\n");
   StringReplace(value, "\t", "\\t");
   if(StringFind(value, " ") >= 0 || StringFind(value, "=") >= 0 || StringFind(value, "\"") >= 0)
      return "\"" + value + "\"";
   return value;
  }

string LoggerSanitizeName(string value)
  {
   StringReplace(value, "\\", "_");
   StringReplace(value, "/", "_");
   StringReplace(value, ":", "_");
   StringReplace(value, "*", "_");
   StringReplace(value, "?", "_");
   StringReplace(value, "\"", "_");
   StringReplace(value, "<", "_");
   StringReplace(value, ">", "_");
   StringReplace(value, "|", "_");
   StringReplace(value, " ", "_");
   return value;
  }

string LoggerTimestamp(datetime value)
  {
   string s = TimeToString(value, TIME_DATE | TIME_SECONDS);
   StringReplace(s, ".", "-");
   return s;
  }

string LoggerDoubleToJson(double value, int digits)
  {
   if(digits < 0)
      digits = 8;
   string s = DoubleToString(value, digits);
   // Trim trailing zeroes for compactness, but keep at least one decimal if not integer.
   int len = StringLen(s);
   int dot = StringFind(s, ".");
   if(dot >= 0)
     {
      int end = len - 1;
      while(end > dot + 1 && StringSubstr(s, end, 1) == "0")
         end--;
      s = StringSubstr(s, 0, end + 1);
      if(StringSubstr(s, StringLen(s) - 1, 1) == ".")
         s = StringSubstr(s, 0, StringLen(s) - 1);
     }
   if(s == "-0" || s == "-0.0" || s == "")
      s = "0";
   return s;
  }

//+------------------------------------------------------------------+
//| Event builder                                                    |
//+------------------------------------------------------------------+
class CLogger;

class LogEvent
  {
private:
   LogLevel          m_level;
   string            m_source;
   string            m_event;
   string            m_keys[];
   string            m_jsonValues[];
   string            m_humanValues[];
   bool              m_rollup;

   int                FindKey(string key)
     {
      for(int i = 0; i < ArraySize(m_keys); i++)
         if(m_keys[i] == key)
            return i;
      return -1;
     }

   void              AddRaw(string key, string jsonValue, string humanValue)
     {
      if(key == "" || jsonValue == "")
         return;
      int idx = FindKey(key);
      if(idx >= 0)
        {
         m_jsonValues[idx] = jsonValue;
         m_humanValues[idx] = humanValue;
         return;
        }
      int n = ArraySize(m_keys);
      ArrayResize(m_keys, n + 1);
      ArrayResize(m_jsonValues, n + 1);
      ArrayResize(m_humanValues, n + 1);
      m_keys[n] = key;
      m_jsonValues[n] = jsonValue;
      m_humanValues[n] = humanValue;
     }

public:
                      LogEvent(LogLevel level, string source, string eventName)
     {
      m_level = level;
      m_source = source;
      m_event = eventName;
      m_rollup = false;
     }

   LogLevel          Level() { return m_level; }
   string            Source() { return m_source; }
   string            EventName() { return m_event; }
   bool              IsRollup() { return m_rollup; }

   void              Str(string key, string value)
     {
      if(value == "")
         return;
      AddRaw(key, LoggerJsonString(value), LoggerQuoteHuman(value));
     }

   void              Int(string key, long value, bool includeZero = false)
     {
      if(value == 0 && !includeZero)
         return;
      string s = IntegerToString(value);
      AddRaw(key, s, s);
     }

   void              Num(string key, double value, int digits = 2, bool includeZero = false)
     {
      if(value == 0.0 && !includeZero)
         return;
      string s = LoggerDoubleToJson(value, digits);
      AddRaw(key, s, s);
     }

   void              Price(string key, double value, int digits = -1, bool includeZero = false)
     {
      if(value == 0.0 && !includeZero)
         return;
      if(digits < 0)
         digits = _Digits;
      string s = LoggerDoubleToJson(value, digits);
      AddRaw(key, s, s);
     }

   void              Bool(string key, bool value, bool includeFalse = false)
     {
      if(!value && !includeFalse)
         return;
      string s = value ? "true" : "false";
      AddRaw(key, s, s);
     }

   void              Raw(string key, string rawJsonValue, string humanValue = "")
     {
      if(rawJsonValue == "")
         return;
      if(humanValue == "")
         humanValue = rawJsonValue;
      AddRaw(key, rawJsonValue, humanValue);
     }

   void              Rollup(bool value = true)
     {
      m_rollup = value;
      Bool("rollup", value, false);
     }

   string            ToJsonLine(string timestamp)
     {
      string line = "{\"ts\":" + LoggerJsonString(timestamp);
      line += ",\"level\":" + LoggerJsonString(LoggerLevelToString(m_level));
      line += ",\"source\":" + LoggerJsonString(m_source);
      line += ",\"event\":" + LoggerJsonString(m_event);
      for(int i = 0; i < ArraySize(m_keys); i++)
        {
         if(m_keys[i] == "")
            continue;
         line += "," + LoggerJsonString(m_keys[i]) + ":" + m_jsonValues[i];
        }
      line += "}";
      return line;
     }

   string            ToHumanLine(string timestamp)
     {
      string line = "[" + timestamp + "] " + LoggerLevelToLabel(m_level) + " ";
      line += m_source + " " + m_event;
      for(int i = 0; i < ArraySize(m_keys); i++)
        {
         if(m_keys[i] == "")
            continue;
         line += " " + m_keys[i] + "=" + m_humanValues[i];
        }
      return line;
     }

   void              Emit();
  };

//+------------------------------------------------------------------+
//| Logger                                                           |
//+------------------------------------------------------------------+
class CLogger
  {
private:
   bool              m_initialized;
   bool              m_fileSinkDisabled;
   bool              m_runStopped;
   string            m_lastError;

   LogLevel          m_level;
   bool              m_levelSet;
   LogMode           m_mode;
   bool              m_modeSet;
   bool              m_console;
   bool              m_archive;
   int               m_retention;
   string            m_pathRoot;
   bool              m_pathRootSet;

   string            m_batch;
   string            m_runId;
   string            m_program;
   string            m_symbol;
   string            m_timeframe;
   string            m_accountMode;
   int               m_period;
   bool              m_tester;
   bool              m_optimization;
   datetime          m_startTime;
   uint              m_startTick;
   double            m_startBalance;
   double            m_startEquity;

   string            m_paramNames[];
   string            m_paramJson[];
   string            m_paramHuman[];

   int               m_errorCount;
   int               m_warnCount;
   int               m_tradesClosedCount;
   int               m_eventCount;

   datetime          NowServer()
     {
      datetime now = TimeTradeServer();
      if(now <= 0)
         now = TimeCurrent();
      return now;
     }

   string            GetTimestamp()
     {
      return LoggerTimestamp(NowServer());
     }

   string            RootPath()
     {
      if(m_pathRootSet)
         return m_pathRoot;
      string program = m_program;
      if(program == "")
        {
         program = MQLInfoString(MQL_PROGRAM_NAME);
         if(program == "")
            program = "Unknown";
        }
      return "Logs\\MQL5_Library\\" + LoggerSanitizeName(program);
     }

   string            FilePath(string relative)
     {
      return RootPath() + "\\" + relative;
     }

   void              EnsureFolder(string path)
     {
      string parts[];
      int count = StringSplit(path, '\\', parts);
      string current = "";
      for(int i = 0; i < count; i++)
        {
         if(parts[i] == "")
            continue;
         if(current == "")
            current = parts[i];
         else
            current = current + "\\" + parts[i];
         FolderCreate(current, FILE_COMMON);
        }
     }

   void              DisableFileSink(string op, int err = -1)
     {
      if(m_fileSinkDisabled)
         return;
      m_fileSinkDisabled = true;
      if(err < 0)
         err = GetLastError();
      m_lastError = StringFormat("%s failed, error %d", op, err);
      Print("[Logger] file sink disabled: ", m_lastError);
     }

   bool              WriteLine(string relativePath, string line, bool truncate)
     {
      if(m_fileSinkDisabled)
         return false;

      int flags = FILE_TXT | FILE_ANSI | FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_COMMON;
      if(!truncate)
         flags |= FILE_READ | FILE_WRITE;
      else
         flags |= FILE_WRITE;

      ResetLastError();
      int handle = FileOpen(relativePath, flags);
      if(handle == INVALID_HANDLE && !truncate)
        {
         // File may not exist yet; create it.
         ResetLastError();
         handle = FileOpen(relativePath, FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_COMMON);
        }
      if(handle == INVALID_HANDLE)
        {
         DisableFileSink("FileOpen(" + relativePath + ")");
         return false;
        }

      if(!truncate)
        {
         ResetLastError();
         if(!FileSeek(handle, 0, SEEK_END))
           {
            int seekErr = GetLastError();
            FileClose(handle);
            DisableFileSink("FileSeek(" + relativePath + ")", seekErr);
            return false;
           }
        }

      ResetLastError();
      uint written = FileWriteString(handle, line + "\n");
      int writeErr = GetLastError();
      FileClose(handle);
      if(written == 0)
        {
         DisableFileSink("FileWriteString(" + relativePath + ")", writeErr);
         return false;
        }
      return true;
     }

   void              PruneDetailFiles()
     {
      if(m_retention <= 0)
         return;

      string filter = RootPath() + "\\runs\\*.jsonl";
      string names[];
      long times[];
      string name;
      ResetLastError();
      long search = FileFindFirst(filter, name, FILE_COMMON);
      if(search == INVALID_HANDLE)
         return;

      string ownFile = m_runId + ".jsonl";
      do
        {
         if(name == ownFile)
            continue;
         string full = RootPath() + "\\runs\\" + name;
         long modified = FileGetInteger(full, FILE_MODIFY_DATE, true);
         int n = ArraySize(names);
         ArrayResize(names, n + 1);
         ArrayResize(times, n + 1);
         names[n] = name;
         times[n] = modified;
        }
      while(FileFindNext(search, name));
      FileFindClose(search);

      // Leave room for the run that is about to write its own detail file.
      int keepOthers = m_retention - 1;
      if(keepOthers < 0)
         keepOthers = 0;
      int total = ArraySize(names);
      while(total > keepOthers)
        {
         int oldest = 0;
         for(int i = 1; i < total; i++)
           {
            if(times[i] < times[oldest])
               oldest = i;
           }
         string victim = RootPath() + "\\runs\\" + names[oldest];
         FileDelete(victim, FILE_COMMON);
         for(int i = oldest; i < total - 1; i++)
           {
            names[i] = names[i + 1];
            times[i] = times[i + 1];
           }
         total--;
         ArrayResize(names, total);
         ArrayResize(times, total);
        }
     }

   string            BuildParamsJson()
     {
      string s = "{";
      for(int i = 0; i < ArraySize(m_paramNames); i++)
        {
         if(i > 0)
            s += ",";
         s += LoggerJsonString(m_paramNames[i]) + ":" + m_paramJson[i];
        }
      s += "}";
      return s;
     }

   string            BuildParamsHuman()
     {
      string s = "{";
      for(int i = 0; i < ArraySize(m_paramNames); i++)
        {
         if(i > 0)
            s += ",";
         s += m_paramNames[i] + "=" + m_paramHuman[i];
        }
      s += "}";
      return s;
     }

   void              EmitDirect(LogEvent &ev, bool countEvent)
     {
      LogLevel level = ev.Level();
      bool isLifecycle = (ev.Source() == "Logger" && (ev.EventName() == "run_started" || ev.EventName() == "run_stopped"));
      if(!isLifecycle && level > m_level)
         return;

      bool allowed = true;
      if(m_mode == LogMode_Summary)
        {
         allowed = false;
         if(level <= LogLevel_Warn)
            allowed = true;
         if(isLifecycle)
            allowed = true;
         if(ev.EventName() == "closed" && (ev.Source() == "Trade" || ev.IsRollup()))
            allowed = true;
        }

      // Console echo follows the active level threshold, independent of the file mode filter.
      if(m_console && !m_optimization)
         Print(HumanEvent(ev));

      if(!allowed)
         return;

      // Serialise the event through LogEvent's public accessors.
      string line = SerializeEvent(ev);
      bool sinkWasDisabled = m_fileSinkDisabled;
      WriteEventLine(line);

      // Count only events that were actually written to the file sink.
      if(countEvent && !sinkWasDisabled && !m_fileSinkDisabled)
        {
         m_eventCount++;
         if(level == LogLevel_Error)
            m_errorCount++;
         else
            if(level == LogLevel_Warn)
               m_warnCount++;
         if(ev.Source() == "Trade" && ev.EventName() == "closed" && !ev.IsRollup())
            m_tradesClosedCount++;
        }
     }

   string            SerializeEvent(LogEvent &ev)
     {
      return ev.ToJsonLine(GetTimestamp());
     }

   string            HumanEvent(LogEvent &ev)
     {
      return ev.ToHumanLine(GetTimestamp());
     }

   void              WriteEventLine(string line)
     {
      if(m_fileSinkDisabled)
         return;

      string detail = "runs\\" + m_runId + ".jsonl";
      if(!m_detailFileStarted)
        {
         WriteLine(FilePath(detail), line, true);
         m_detailFileStarted = true;
        }
      else
         WriteLine(FilePath(detail), line, false);

      if(!m_optimization)
        {
         if(m_eventIsRunStart)
           {
            WriteLine(FilePath("current.jsonl"), line, true);
            m_currentStarted = true;
           }
         else
            if(m_currentStarted)
               WriteLine(FilePath("current.jsonl"), line, false);
        }

      if(m_archive)
        {
         string archive = "archive\\" + m_runId + ".jsonl";
         if(!m_archiveStarted)
           {
            EnsureFolder(RootPath() + "\\archive");
            WriteLine(FilePath(archive), line, true);
            m_archiveStarted = true;
           }
         else
            WriteLine(FilePath(archive), line, false);
        }
     }

   bool              m_detailFileStarted;
   bool              m_currentStarted;
   bool              m_archiveStarted;
   bool              m_eventIsRunStart;

   void              EnsureInit()
     {
      if(m_initialized)
         return;
      m_initialized = true;

      m_program = MQLInfoString(MQL_PROGRAM_NAME);
      if(m_program == "")
         m_program = "Unknown";
      m_symbol = _Symbol;
      m_period = PeriodSeconds() / 60;
      string tf = EnumToString((ENUM_TIMEFRAMES)_Period);
      StringReplace(tf, "PERIOD_", "");
      m_timeframe = tf;

      long mode = AccountInfoInteger(ACCOUNT_TRADE_MODE);
      if(mode == ACCOUNT_TRADE_MODE_DEMO)
         m_accountMode = "demo";
      else
         if(mode == ACCOUNT_TRADE_MODE_CONTEST)
            m_accountMode = "contest";
         else
            m_accountMode = "real";

      m_tester = (MQLInfoInteger(MQL_TESTER) != 0);
      m_optimization = (MQLInfoInteger(MQL_OPTIMIZATION) != 0);

      if(!m_levelSet)
         m_level = LogLevel_Info;
      if(!m_modeSet)
         m_mode = m_optimization ? LogMode_Summary : LogMode_Full;
      if(m_retention <= 0)
         m_retention = 100;

      m_startTime = NowServer();
      m_startTick = GetTickCount();
      m_startBalance = AccountInfoDouble(ACCOUNT_BALANCE);
      m_startEquity = AccountInfoDouble(ACCOUNT_EQUITY);

      ulong micro = GetMicrosecondCount();
      MathSrand((int)((micro & 0x7FFFFFFF) ^ (ulong)GetTickCount()));
      m_runId = LoggerSanitizeName(TimeToString(m_startTime, TIME_DATE | TIME_MINUTES | TIME_SECONDS));
      StringReplace(m_runId, "-", "");
      StringReplace(m_runId, ":", "");
      StringReplace(m_runId, ".", "");
      m_runId += "_" + IntegerToString((long)(micro % 1000000)) + "_" + IntegerToString(MathRand() % 10000);

      EnsureFolder(RootPath());
      EnsureFolder(RootPath() + "\\runs");
      if(m_archive)
         EnsureFolder(RootPath() + "\\archive");

      PruneDetailFiles();

      m_eventIsRunStart = true;
      LogEvent start(LogLevel_Info, "Logger", "run_started");
      start.Str("run_id", m_runId);
      start.Str("program", m_program);
      start.Str("symbol", m_symbol);
      start.Str("timeframe", m_timeframe);
      start.Int("period", m_period);
      start.Bool("tester", m_tester, true);
      start.Bool("optimization", m_optimization, true);
      start.Str("account_mode", m_accountMode);
      start.Str("batch", m_batch);
      if(ArraySize(m_paramNames) > 0)
        {
         start.Raw("params", BuildParamsJson(), BuildParamsHuman());
        }
      EmitDirect(start, false);
      m_eventIsRunStart = false;
     }

   void              AppendRunSummary(string line)
     {
      if(m_optimization || m_fileSinkDisabled)
         return;
      WriteLine(FilePath("runs.jsonl"), line, false);
     }

   string            BuildSummaryLine()
     {
      long duration = (long)GetTickCount() - (long)m_startTick;
      string s = "{";
      s += "\"ts\":" + LoggerJsonString(LoggerTimestamp(NowServer()));
      s += ",\"run_id\":" + LoggerJsonString(m_runId);
      s += ",\"program\":" + LoggerJsonString(m_program);
      s += ",\"symbol\":" + LoggerJsonString(m_symbol);
      s += ",\"timeframe\":" + LoggerJsonString(m_timeframe);
      s += ",\"period\":" + IntegerToString(m_period);
      if(m_batch != "")
         s += ",\"batch\":" + LoggerJsonString(m_batch);
      if(m_tester)
         s += ",\"tester\":true";
      if(ArraySize(m_paramNames) > 0)
         s += ",\"params\":" + BuildParamsJson();
      s += ",\"duration_ms\":" + IntegerToString(duration);

      if(m_tester)
        {
         double profit = TesterStatistics(STAT_PROFIT);
         double balanceDD = TesterStatistics(STAT_BALANCE_DD);
         double trades = TesterStatistics(STAT_TRADES);
         double profitFactor = TesterStatistics(STAT_PROFIT_FACTOR);
         double expectedPayoff = TesterStatistics(STAT_EXPECTED_PAYOFF);
         double recoveryFactor = TesterStatistics(STAT_RECOVERY_FACTOR);
         if(profit != 0.0)
            s += ",\"profit\":" + LoggerDoubleToJson(profit, 2);
         if(balanceDD != 0.0)
            s += ",\"balance_dd\":" + LoggerDoubleToJson(balanceDD, 2);
         if(trades != 0.0)
            s += ",\"trades\":" + LoggerDoubleToJson(trades, 0);
         if(profitFactor != 0.0)
            s += ",\"profit_factor\":" + LoggerDoubleToJson(profitFactor, 2);
         if(expectedPayoff != 0.0)
            s += ",\"expected_payoff\":" + LoggerDoubleToJson(expectedPayoff, 2);
         if(recoveryFactor != 0.0)
            s += ",\"recovery_factor\":" + LoggerDoubleToJson(recoveryFactor, 2);
        }
      else
        {
         double balanceChange = AccountInfoDouble(ACCOUNT_BALANCE) - m_startBalance;
         double equityChange = AccountInfoDouble(ACCOUNT_EQUITY) - m_startEquity;
         if(balanceChange != 0.0)
            s += ",\"balance_change\":" + LoggerDoubleToJson(balanceChange, 2);
         if(equityChange != 0.0)
            s += ",\"equity_change\":" + LoggerDoubleToJson(equityChange, 2);
        }

      s += ",\"errors\":" + IntegerToString(m_errorCount);
      s += ",\"warns\":" + IntegerToString(m_warnCount);
      s += ",\"trades_closed\":" + IntegerToString(m_tradesClosedCount);
      s += ",\"events\":" + IntegerToString(m_eventCount);
      s += "}";
      return s;
     }

   void              EmitRunStopped()
     {
      long duration = (long)GetTickCount() - (long)m_startTick;

      LogEvent stop(LogLevel_Info, "Logger", "run_stopped");
      stop.Str("run_id", m_runId);
      stop.Int("duration_ms", duration, true);
      stop.Int("errors", m_errorCount, true);
      stop.Int("warns", m_warnCount, true);
      stop.Int("trades_closed", m_tradesClosedCount, true);
      stop.Int("events", m_eventCount, true);

      if(m_tester)
        {
         double profit = TesterStatistics(STAT_PROFIT);
         double balanceDD = TesterStatistics(STAT_BALANCE_DD);
         double trades = TesterStatistics(STAT_TRADES);
         double profitFactor = TesterStatistics(STAT_PROFIT_FACTOR);
         double expectedPayoff = TesterStatistics(STAT_EXPECTED_PAYOFF);
         double recoveryFactor = TesterStatistics(STAT_RECOVERY_FACTOR);
         stop.Num("profit", profit, 2);
         stop.Num("balance_dd", balanceDD, 2);
         stop.Num("trades", trades, 0);
         stop.Num("profit_factor", profitFactor, 2);
         stop.Num("expected_payoff", expectedPayoff, 2);
         stop.Num("recovery_factor", recoveryFactor, 2);
        }
      else
        {
         double balanceChange = AccountInfoDouble(ACCOUNT_BALANCE) - m_startBalance;
         double equityChange = AccountInfoDouble(ACCOUNT_EQUITY) - m_startEquity;
         stop.Num("balance_change", balanceChange, 2);
         stop.Num("equity_change", equityChange, 2);
        }

      // run_stopped must be written regardless of Summary filtering.
      string line = SerializeEvent(stop);
      WriteEventLine(line);
      if(m_console && !m_optimization)
         Print(HumanEvent(stop));

      AppendRunSummary(BuildSummaryLine());
     }

public:
                      CLogger()
     {
      m_initialized = false;
      m_fileSinkDisabled = false;
      m_runStopped = false;
      m_detailFileStarted = false;
      m_currentStarted = false;
      m_archiveStarted = false;
      m_eventIsRunStart = false;
      m_lastError = "";
      m_level = LogLevel_Info;
      m_levelSet = false;
      m_mode = LogMode_Full;
      m_modeSet = false;
      m_console = false;
      m_archive = false;
      m_retention = 100;
      m_pathRootSet = false;
      m_batch = "";
      m_runId = "";
      m_program = "";
      m_symbol = "";
      m_timeframe = "";
      m_period = 0;
      m_accountMode = "";
      m_tester = false;
      m_optimization = false;
      m_startTime = 0;
      m_startTick = 0;
      m_startBalance = 0.0;
      m_startEquity = 0.0;
      m_errorCount = 0;
      m_warnCount = 0;
      m_tradesClosedCount = 0;
      m_eventCount = 0;
     }

   void              Configure(int level = -1, int mode = -1, int console = -1, int archive = -1, int retention = -1, string pathRoot = "", string batch = "")
     {
      if(level >= LogLevel_Error && level <= LogLevel_Debug)
        {
         m_level = (LogLevel)level;
         m_levelSet = true;
        }
      if(mode == LogMode_Full || mode == LogMode_Summary)
        {
         m_mode = (LogMode)mode;
         m_modeSet = true;
        }
      if(console >= 0)
         m_console = (console != 0);
      if(archive >= 0)
         m_archive = (archive != 0);
      if(retention >= 0)
         m_retention = (retention == 0) ? 100 : retention;
      if(batch != "")
         m_batch = batch;
      if(pathRoot != "")
        {
         m_pathRoot = pathRoot;
         m_pathRootSet = true;
         if(m_initialized)
           {
            EnsureFolder(RootPath());
            EnsureFolder(RootPath() + "\\runs");
            if(m_archive)
               EnsureFolder(RootPath() + "\\archive");
           }
        }
     }

   void              ResetRunHistory(bool clearIndex = true)
     {
      EnsureFolder(RootPath() + "\\runs");
      string filter = RootPath() + "\\runs\\*.jsonl";
      string name;
      ResetLastError();
      long search = FileFindFirst(filter, name, FILE_COMMON);
      if(search != INVALID_HANDLE)
        {
         do
           {
            FileDelete(RootPath() + "\\runs\\" + name, FILE_COMMON);
           }
         while(FileFindNext(search, name));
         FileFindClose(search);
        }
      if(clearIndex)
         FileDelete(FilePath("runs.jsonl"), FILE_COMMON);
      m_detailFileStarted = false;
      m_currentStarted = false;
      m_archiveStarted = false;
     }

   void              SetLevel(LogLevel level)
     {
      m_level = level;
      m_levelSet = true;
     }

   void              SetMode(LogMode mode)
     {
      m_mode = mode;
      m_modeSet = true;
     }

   void              EnableConsole(bool enabled)
     {
      m_console = enabled;
     }

   void              SetArchive(bool enabled)
     {
      m_archive = enabled;
     }

   void              SetRetention(int keepNewest)
     {
      if(keepNewest > 0)
         m_retention = keepNewest;
     }

   void              SetBatch(string name)
     {
      m_batch = name;
     }

   void              SetRunParam(string name, string value)
     {
      SetRunParamRaw(name, LoggerJsonString(value), LoggerQuoteHuman(value));
     }

   void              SetRunParamInt(string name, long value)
     {
      SetRunParamRaw(name, IntegerToString(value), IntegerToString(value));
     }

   void              SetRunParamDouble(string name, double value)
     {
      string s = LoggerDoubleToJson(value, 8);
      SetRunParamRaw(name, s, s);
     }

   void              SetRunParamBool(string name, bool value)
     {
      string s = value ? "true" : "false";
      SetRunParamRaw(name, s, s);
     }

   void              SetRunParamRaw(string name, string jsonValue, string humanValue)
     {
      if(name == "")
         return;
      for(int i = 0; i < ArraySize(m_paramNames); i++)
         if(m_paramNames[i] == name)
           {
            m_paramJson[i] = jsonValue;
            m_paramHuman[i] = humanValue;
            return;
           }
      int n = ArraySize(m_paramNames);
      ArrayResize(m_paramNames, n + 1);
      ArrayResize(m_paramJson, n + 1);
      ArrayResize(m_paramHuman, n + 1);
      m_paramNames[n] = name;
      m_paramJson[n] = jsonValue;
      m_paramHuman[n] = humanValue;
     }

   string            LastError() { return m_lastError; }

   void              Init()
     {
      EnsureInit();
     }

   LogEvent          Log(LogLevel level, string source, string eventName)
     {
      return LogEvent(level, source, eventName);
     }

   LogEvent          Error(string source, string eventName)
     {
      return LogEvent(LogLevel_Error, source, eventName);
     }

   LogEvent          Warn(string source, string eventName)
     {
      return LogEvent(LogLevel_Warn, source, eventName);
     }

   LogEvent          Info(string source, string eventName)
     {
      return LogEvent(LogLevel_Info, source, eventName);
     }

   LogEvent          Debug(string source, string eventName)
     {
      return LogEvent(LogLevel_Debug, source, eventName);
     }

   void              Emit(LogEvent &ev)
     {
      EnsureInit();
      EmitDirect(ev, true);
     }

   void              Shutdown()
     {
      if(m_runStopped)
         return;
      EnsureInit();
      m_runStopped = true;
      EmitRunStopped();
     }
  };

CLogger Logger;

//+------------------------------------------------------------------+
//| LogEvent / CLogger method bodies                                 |
//+------------------------------------------------------------------+
void LogEvent::Emit()
  {
   Logger.Emit(this);
  }

#endif
