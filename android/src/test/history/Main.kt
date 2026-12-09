import kotlinx.coroutines.*
import java.util.concurrent.atomic.AtomicInteger

annotation class RequiresApi(val value: Int)
object Build { const val ID="test"; object VERSION { const val SDK_INT=36 }; object VERSION_CODES { const val O=26 } }
object Log { fun d(tag:String, value:String) {}; fun i(tag:String, value:String) {}; fun e(tag:String, value:String) {} }
class NoConnectionException: Exception()
data class YuchengSleepData(val startTimeStamp:Long=10,val endTimeStamp:Long=20)
data class YuchengSportData(val startTimeStamp:Long=10,val endTimeStamp:Long=20,val steps:Long=1,val calories:Long=1,val distance:Long=1) { val startDate get()=java.time.LocalDate.now() }
data class YuchengHealthData(val startTimestamp:Long=10)
data class YuchengHealthSportData(val healthData:List<YuchengHealthData>,val sportData:List<YuchengSportData>)
data class YuchengSleepHistory(val data: List<YuchengSleepData>, val cleanupReceipt: String?)
data class YuchengHealthSportHistory(val data: YuchengHealthSportData, val cleanupReceipt: String?)
interface YuchengSleepEvent
interface YuchengHealthEvent
class YuchengSleepDataEvent(val sleepData:YuchengSleepData):YuchengSleepEvent
class YuchengSleepTimeOutEvent(val isTimeout:Boolean):YuchengSleepEvent
class YuchengHealthDataEvent(val healthData:YuchengHealthSportData):YuchengHealthEvent
class YuchengHealthTimeOutEvent(val isTimeout:Boolean):YuchengHealthEvent
class YuchengSleepDataConverter(val gson:Any?=null) { fun convert(value:Any?):YuchengSleepData { check(value != "bad"); return YuchengSleepData() } }
class YuchengSportDataConverter(val gson:Any?=null) { fun convert(value:Any?):YuchengSportData { check(value != "bad"); return YuchengSportData() } }
class YuchengHealthDataConverter(val gson:Any?=null) { fun convert(value:Any?):YuchengHealthData { check(value != "bad"); return YuchengHealthData() } }
object Constants { object BLEState { const val Connected = 6 }; object DATATYPE { const val Health_HistorySleep=1; const val Health_HistorySport=2; const val Health_HistoryAll=3; const val Health_DeleteSleep=4; const val Health_DeleteSport=5; const val Health_DeleteAll=6 } }
class TestGatt(val device: TestDevice)
class TestDevice(val address: String)
object YCBTClient {
 var transport = TestGatt(TestDevice("ring"))
 fun getGatt(): TestGatt? = transport
 var onDelete: (Int) -> Unit = {}
 var beforeReadReply: ((Int, () -> Unit) -> Unit)? = null
 var beforeDeleteReply: ((() -> Unit) -> Unit)? = null
 var deleteCode = 0
 var deleteTimeout = false
 val scope=CoroutineScope(Dispatchers.Default+SupervisorJob())
 val modes=mutableMapOf<Int,String>(); val reads=mutableListOf<Int>(); val deletes=mutableListOf<Int>()
 fun healthHistoryData(type:Int, callback:(Int,Float,HashMap<String,Any>?) -> Unit) {
   synchronized(reads) { reads.add(type) }
   val mode=modes[type] ?: "success"
   if(mode=="throw") throw IllegalStateException("injected SDK failure")
   if(mode=="timeout") return
   scope.launch {
     delay(if(mode=="late") 150L else 3L)
     val data=if(mode=="null") null else hashMapOf<String,Any>("data" to if(mode=="empty") emptyList<String>() else listOf(if(mode=="bad") "bad" else "sample"))
     try { val send = { callback(if(mode=="error") 7 else 0,0f,data); if(mode=="duplicate") callback(0,0f,data) }; beforeReadReply?.invoke(type,send) ?: send() } catch (e:Exception) { /* Old code lets converter exceptions escape SDK thread. */ }
   }
 }
 fun deleteHealthHistoryData(type:Int, callback:(Int,Float,HashMap<String,Any>?) -> Unit) { deletes.add(type); onDelete(type); if (!deleteTimeout) { val send = { callback(deleteCode,0f,null) }; beforeDeleteReply?.invoke(send) ?: send() } }
}
class Storage { fun readFlavor()="test" }
class TokenStorage { data class Token(val access:String="fixture"); fun getToken(flavor:Any)=Token() }
object YuchengFlavor { fun fromString(value:String)="test" }
object YuchengInternetChecker { var online=true; suspend fun hasInternet(client:Any)=online }
object ApiClient { fun forHistoryRead(storage:Any, config:Any, flavor:Any, bearer:String)=Any(); fun getClientForCheckInternet()=Any(); fun getClient(apiConfig:Any,tokenStorage:Any,flavor:Any)=Any() }
class YuchengApiConfig { val sleepBaseUrl="http://test.invalid"; val healthBaseUrl="http://test.invalid"; companion object { fun fromFlavor(value:Any)=YuchengApiConfig() } }
data class StartEndTimestamp(val start:Long=0,val end:Long=100) { companion object { var serviceRange=StartEndTimestamp(); fun service()=serviceRange; fun default()=StartEndTimestamp() } }
class YuchengRepository(client:Any,config:Any) {
 companion object { fun sleepBody(data:List<YuchengSleepData>, id:String) = ProductionRepository.sleepBody(data,id); val sent=mutableListOf<String>(); var sleepError:Exception?=null; var healthError:Exception?=null; var httpClient:OkHttpClient?=null }
 suspend fun saveSleep(data:List<YuchengSleepData>, id:String) { sent.add("sleep"); sleepError?.let {throw it}; httpClient?.let { ProductionRepository(it,YuchengApiConfig()).saveSleep(data,id) } }
 suspend fun saveHealth(data:YuchengHealthSportData, id:String) { sent.add("health"); healthError?.let {throw it}; httpClient?.let { ProductionRepository(it,YuchengApiConfig()).saveHealth(data,id) } }
}
typealias GsonBuilder = com.google.gson.GsonBuilder
fun YuchengSleepData.toJson()=emptyMap<String,Any>()
fun YuchengSportData.toJson()=emptyMap<String,Any>()
fun YuchengHealthData.toJson()=emptyMap<String,Any>()
fun Long.isValidEpochMs()=true
fun String.toMediaType()=this
fun String.toRequestBody(media:String)=this
object YuchengApiConstants { const val sleep="/sleep"; const val health="/health" }
class Request(val url:String,val body:String) { class Builder { var url=""; var body=""; fun header(name:String,value:String)=this; fun url(value:String)=apply {url=value}; fun post(value:String)=apply {body=value}; fun build()=Request(url,body) } }
class OkHttpClient(val code:Int=200,val error:Exception?=null,val responseBody:String="{}") {
 val requests=mutableListOf<Request>()
 fun newCall(request:Request)=apply { requests.add(request) }
 fun execute():Response { error?.let { throw it }; return Response(code,responseBody) }
}
class Response(val code:Int,val body:String):AutoCloseable { val isSuccessful get()=code in 200..299; override fun close() {} }
var passed=0; var failed=0
suspend fun test(name:String, body:suspend () -> Unit) {
 YuchengBackgroundSleep.begin=null; YuchengInternetChecker.online=true
 YCBTClient.deletes.clear(); YCBTClient.onDelete={}; YCBTClient.beforeReadReply=null; YCBTClient.beforeDeleteReply=null; YCBTClient.deleteTimeout=false; YCBTClient.deleteCode=0
 YCBTClient.transport=TestGatt(TestDevice("ring")); YuchengCore.connected=true; StartEndTimestamp.serviceRange=StartEndTimestamp()
 YCBTClient.modes.clear(); YCBTClient.reads.clear(); YuchengRepository.sent.clear(); YuchengRepository.sleepError=null; YuchengRepository.healthError=null; YuchengRepository.httpClient=null
 try { body(); println("PASS $name"); passed++ } catch(e:Throwable) { println("FAIL $name: $e"); failed++ }
}
suspend fun sleepRead(events:(YuchengSleepEvent)->Unit={}) = YuchengCore.getSleepData(false,0,100,YuchengSleepDataConverter(),onSleepData=events)
suspend fun healthRead(events:(YuchengHealthEvent)->Unit={}) = YuchengCore.getHealthSportData(false,0,100,YuchengSportDataConverter(),YuchengHealthDataConverter(),onHealthData=events)
suspend fun deleteSleep(receipt: String? = null):Boolean {
 val reply=CompletableDeferred<Boolean>(); val count=AtomicInteger()
 HistoryHost().deleteSleepData(receipt) { count.incrementAndGet(); reply.complete(it.getOrThrow()) }
 val result=withTimeout(200) {reply.await()}; delay(80); check(count.get()==1); return result
}
suspend fun deleteHealth(receipt: String? = null):Boolean {
 val reply=CompletableDeferred<Boolean>(); val count=AtomicInteger()
 HistoryHost().deleteHealthSportData(receipt) { count.incrementAndGet(); reply.complete(it.getOrThrow()) }
 val result=withTimeout(200) {reply.await()}; delay(80); check(count.get()==1); return result
}
private suspend fun <T> hostRead(start: Long, call: (Long, Long, (Result<T>) -> Unit) -> Unit): T {
  val reply=CompletableDeferred<Result<T>>()
  call(start, 100) { reply.complete(it) }
  return withTimeout(1000) { reply.await().getOrThrow() }
}

suspend fun sleepHistory(start: Long = 0) = hostRead(start, HistoryHost()::getSleepHistory)
suspend fun healthHistory(start: Long = 0) = hostRead(start, HistoryHost()::getHealthSportHistory)

fun main() = runBlocking {
 test("only_latest_receipt_clears_its_category_once") {
   val old = checkNotNull(sleepHistory().cleanupReceipt)
   val latest = checkNotNull(sleepHistory().cleanupReceipt)
   val health = checkNotNull(healthHistory().cleanupReceipt)
   check(old != latest)
   check(!deleteSleep(old) && !deleteSleep(health) && !deleteSleep() && !deleteHealth(latest))
   check(YCBTClient.deletes.isEmpty())
   check(deleteSleep(latest) && !deleteSleep(latest) && deleteHealth(health) && !deleteHealth(health))
   check(YCBTClient.deletes == listOf(4,6,5))
 }
 for (background in listOf("complete", "clipped", "error")) {
   test("background_${background}_revokes_old_receipt_then_new_full_read_can_clear") {
     val sleep = checkNotNull(sleepHistory().cleanupReceipt)
     val health = checkNotNull(healthHistory().cleanupReceipt)
     if (background == "clipped") StartEndTimestamp.serviceRange=StartEndTimestamp(15,100)
     if (background == "error") for (type in 1..3) YCBTClient.modes[type]="error"
     YuchengBleService().readData()
     check(!deleteSleep(sleep) && !deleteHealth(health) && YCBTClient.deletes.isEmpty())
     YCBTClient.modes.clear()
     check(deleteSleep(sleepHistory().cleanupReceipt) && deleteHealth(healthHistory().cleanupReceipt))
   }
 }
 test("legacy_reads_revoke_receipts") {
   val sleep = checkNotNull(sleepHistory().cleanupReceipt)
   val health = checkNotNull(healthHistory().cleanupReceipt)
   hostRead(0, HistoryHost()::getSleepData); hostRead(0, HistoryHost()::getHealthSportData)
   check(!deleteSleep(sleep) && !deleteHealth(health) && YCBTClient.deletes.isEmpty())
 }
 test("empty_filtered_and_partial_reads_cannot_clear") {
   val sleep = checkNotNull(sleepHistory().cleanupReceipt)
   val health = checkNotNull(healthHistory().cleanupReceipt)
   check(sleepHistory(15).cleanupReceipt == null && healthHistory(15).cleanupReceipt == null)
   for (type in 1..3) YCBTClient.modes[type]="empty"
   check(sleepHistory().cleanupReceipt == null && healthHistory().cleanupReceipt == null)
   YCBTClient.modes[2]="success"; YCBTClient.modes[3]="error"
   val partial = healthHistory()
   check(partial.data.sportData.isNotEmpty() && partial.cleanupReceipt == null)
   check(!deleteSleep(sleep) && !deleteHealth(health) && YCBTClient.deletes.isEmpty())
 }
 for (change in listOf("disconnect","other_ring","new_gatt","same_gatt_reconnect")) {
   test("receipt_rejected_after_$change") {
     val receipt = checkNotNull(sleepHistory().cleanupReceipt)
     when(change) {
       "disconnect" -> YuchengCore.connected=false
       "other_ring" -> YCBTClient.transport=TestGatt(TestDevice("other"))
       "new_gatt" -> YCBTClient.transport=TestGatt(TestDevice("ring"))
       "same_gatt_reconnect" -> YuchengCore.historyConnectionStateChanged(3)
     }
     check(!deleteSleep(receipt) && YCBTClient.deletes.isEmpty())
   }
 }
 test("reconnect_between_health_and_sport_stops_second_command") {
   val receipt=checkNotNull(healthHistory().cleanupReceipt)
   YCBTClient.onDelete={ if (it==6) YuchengCore.historyConnectionStateChanged(3) }
   check(!deleteHealth(receipt) && !deleteHealth(receipt) && YCBTClient.deletes==listOf(6))
 }
 for (failure in listOf("error","timeout")) {
   test("delete_${failure}_consumes_receipt") {
     val receipt=checkNotNull(sleepHistory().cleanupReceipt)
     if (failure=="timeout") YCBTClient.deleteTimeout=true else YCBTClient.deleteCode=1
     check(!deleteSleep(receipt) && !deleteSleep(receipt) && YCBTClient.deletes==listOf(4))
     YCBTClient.deleteTimeout=false; YCBTClient.deleteCode=0
     check(deleteSleep(sleepHistory().cleanupReceipt))
   }
 }
 for ((emptyType, commands) in listOf(2 to listOf(6), 3 to listOf(5))) {
   test("complete_health_read_skips_empty_category_$emptyType") {
     YCBTClient.modes[emptyType]="empty"
     check(deleteHealth(checkNotNull(healthHistory().cleanupReceipt)))
     check(YCBTClient.deletes==commands)
   }
 }
 test("overlapping_reads_both_lose_receipt_then_later_read_recovers") {
   val saved = CompletableDeferred<() -> Unit>()
   YCBTClient.beforeReadReply={ _, reply -> saved.complete(reply) }
   val first = async { sleepHistory() }
   val release = withTimeout(1000) { saved.await() }
   YCBTClient.beforeReadReply = null
   val second = sleepHistory()
   release()
   check(second.cleanupReceipt == null && first.await().cleanupReceipt == null)
   check(deleteSleep(sleepHistory().cleanupReceipt))
 }
 test("connection_change_while_reading_returns_no_receipt") {
   YCBTClient.beforeReadReply={ _, reply -> YuchengCore.historyConnectionStateChanged(3); reply() }
   check(sleepHistory().cleanupReceipt == null)
 }
 test("replay_and_read_during_delete_stop_second_command") {
   val receipt = checkNotNull(healthHistory().cleanupReceipt)
   val saved = CompletableDeferred<() -> Unit>()
   YCBTClient.beforeDeleteReply = { saved.complete(it) }
   val first = async { deleteHealth(receipt) }
   val release = withTimeout(1000) { saved.await() }
   val replay = async { deleteHealth(receipt) }
   check(runCatching { healthHistory() }.isFailure)
   YCBTClient.beforeDeleteReply = null
   release()
   check(!first.await() && !replay.await() && YCBTClient.deletes == listOf(6))
   check(deleteHealth(healthHistory().cleanupReceipt))
 }
 test("host_stages_offline_sleep_before_health") {
   var staged = 0
   YuchengInternetChecker.online = false
   YuchengBackgroundSleep.begin = { base, address, token ->
     check(base=="http://test.invalid" && address=="ring" && token=="fixture");
     { body:String ->
       check(com.google.gson.JsonParser.parseString(body).asJsonObject.getAsJsonObject("data").getAsJsonArray("sleep_data").size()==1)
       staged++
     }
   }
   YuchengBleService().readData()
   check(staged==1 && YuchengRepository.sent.isEmpty() && YCBTClient.reads==listOf(1))
 }
 test("empty_background_reads_post_both_payloads_without_delete") {
   val client=OkHttpClient(responseBody="""{"saved_sessions":[],"saved_health_data":[],"should_clear_sleep_data":true,"should_clear_health_data":true}""")
   YuchengRepository.httpClient=client
   for(type in listOf(1,2,3)) YCBTClient.modes[type]="empty"
   val deletesBefore=YCBTClient.deletes.size
   YuchengBleService().readData()
   check(client.requests.map {it.url}==listOf("http://test.invalid/sleep","http://test.invalid/health"))
   check(com.google.gson.JsonParser.parseString(client.requests[0].body).asJsonObject.getAsJsonObject("data").getAsJsonArray("sleep_data").size()==0)
   check(client.requests[1].body.contains("\"health_data\": []") && client.requests[1].body.contains("\"sport_data\": []"))
   check(YCBTClient.deletes.size==deletesBefore)
 }
 test("complete_read_ack_deletes_history") {
   val sleep=sleepHistory(); val health=healthHistory(); check(deleteSleep(sleep.cleanupReceipt)); check(deleteHealth(health.cleanupReceipt)); check(YCBTClient.deletes.toSet()==setOf(4,5,6)); YCBTClient.deletes.clear()
 }
 test("active_read_rejects_automatic_delete") {
   YCBTClient.modes[1]="late"; val pending=async { runCatching {sleepRead()} }; delay(5)
   check(!deleteSleep()); check(YCBTClient.deletes.isEmpty()); pending.await(); delay(170)
 }

 for(mode in listOf("success","empty","null","error","throw","timeout","bad","duplicate","late")) {
   test("sleep_$mode") {
     YCBTClient.modes[1]=mode; val count=AtomicInteger(); val result=runCatching { sleepRead { if(it is YuchengSleepDataEvent) count.incrementAndGet() } }
     delay(170)
     if(mode in listOf("success","empty","duplicate")) { check(result.isSuccess); check(result.getOrThrow().size == if(mode=="empty") 0 else 1); check(count.get() == if(mode=="empty") 0 else 1) }
     else { check(result.isFailure); check(count.get()==0) }
   }
 }
 for((sport,health) in listOf("success" to "success","empty" to "empty","success" to "throw","throw" to "success","timeout" to "success","success" to "timeout","empty" to "error","error" to "empty","timeout" to "timeout","error" to "error")) {
   test("health_${sport}_${health}") {
     YCBTClient.modes[2]=sport; YCBTClient.modes[3]=health
     var event:YuchengHealthSportData?=null
     val result=runCatching { healthRead { if(it is YuchengHealthDataEvent) event=it.healthData } }
     check(YCBTClient.reads.containsAll(listOf(2,3)))
     val success=sport=="success" || health=="success" || sport=="empty" && health=="empty"
     check(result.isSuccess==success)
     if(success) { check(result.getOrThrow().sportData.size==if(sport=="success") 1 else 0); check(result.getOrThrow().healthData.size==if(health=="success") 1 else 0); check(event==result.getOrThrow()) }
   }
 }
 test("read_sleep_failure_still_uploads_health") { YCBTClient.modes[1]="throw"; YuchengBleService().readData(); check(YuchengRepository.sent==listOf("health")) }
 test("read_health_failure_still_uploads_sleep") { YCBTClient.modes[2]="throw"; YCBTClient.modes[3]="throw"; YuchengBleService().readData(); check(YuchengRepository.sent==listOf("sleep")) }
 for(failure in listOf("throw","error","null","timeout")) {
   test("failed_sleep_${failure}_only_posts_successful_empty_health") {
     YCBTClient.modes[1]=failure; YCBTClient.modes[2]="empty"; YCBTClient.modes[3]="empty"
     YuchengBleService().readData(); check(YuchengRepository.sent==listOf("health"))
   }
   test("failed_health_${failure}_only_posts_successful_empty_sleep") {
     YCBTClient.modes[1]="empty"; YCBTClient.modes[2]=failure; YCBTClient.modes[3]=failure
     YuchengBleService().readData(); check(YuchengRepository.sent==listOf("sleep"))
   }
 }
 test("failed_reads_do_not_post_fake_empty_payloads") {
   for(type in listOf(1,2,3)) YCBTClient.modes[type]="error"
   YuchengBleService().readData(); check(YuchengRepository.sent.isEmpty())
 }
 test("empty_sleep_upload_failure_still_posts_empty_health") {
   for(type in listOf(1,2,3)) YCBTClient.modes[type]="empty"
   val client=OkHttpClient(code=500); YuchengRepository.httpClient=client
   YuchengBleService().readData()
   check(client.requests.map {it.url}==listOf("http://test.invalid/sleep","http://test.invalid/health"))
 }
 test("upload_sleep_failure_still_uploads_health") { YuchengRepository.sleepError=IllegalStateException("upload"); YuchengBleService().sendDataToServer(YuchengRepository(Any(),YuchengApiConfig()),listOf(YuchengSleepData()),YuchengHealthSportData(listOf(YuchengHealthData()),emptyList())); check(YuchengRepository.sent==listOf("sleep","health")) }
 test("upload_cancel_does_not_upload_health") { YuchengRepository.sleepError=CancellationException("cancel"); check(runCatching { YuchengBleService().sendDataToServer(YuchengRepository(Any(),YuchengApiConfig()),listOf(YuchengSleepData()),YuchengHealthSportData(listOf(YuchengHealthData()),emptyList())) }.exceptionOrNull() is CancellationException); check(YuchengRepository.sent==listOf("sleep")) }
 test("read_cancel_does_not_continue") { YCBTClient.modes[2]="timeout"; val job=async { healthRead() }; delay(10); job.cancel(); check(runCatching { job.await() }.exceptionOrNull() is CancellationException); check(3 !in YCBTClient.reads) }
 test("partial_ack_retains_unread_history_after_later_full_read") {
   YCBTClient.modes[3]="throw"; check(healthRead().sportData.isNotEmpty())
   check(!deleteHealth()); check(YCBTClient.deletes.isEmpty())
   YCBTClient.modes.clear(); healthRead(); check(!deleteHealth()); check(YCBTClient.deletes.isEmpty())
 }
 test("failed_sleep_ack_retains_history_after_later_full_read") {
   YCBTClient.modes[1]="null"; check(runCatching {sleepRead()}.isFailure)
   YCBTClient.modes.clear(); sleepRead(); check(!deleteSleep()); check(YCBTClient.deletes.isEmpty())
 }
 test("upload_health_failure_preserves_sleep_attempt") {
   YuchengRepository.healthError=IllegalStateException("upload")
   YuchengBleService().sendDataToServer(YuchengRepository(Any(),YuchengApiConfig()),listOf(YuchengSleepData()),YuchengHealthSportData(listOf(YuchengHealthData()),emptyList()))
   check(YuchengRepository.sent==listOf("sleep","health"))
 }
 for(category in listOf("sleep","health")) for(failure in listOf("http","io","cancel","success")) {
   test("repository_${category}_${failure}") {
     val repo=ProductionRepository(OkHttpClient(if(failure=="http") 500 else 200, when(failure) { "io" -> java.io.IOException("network"); "cancel" -> CancellationException("cancel"); else -> null }), YuchengApiConfig())
     val result=runCatching { if(category=="sleep") repo.saveSleep(listOf(YuchengSleepData()),"test") else repo.saveHealth(YuchengHealthSportData(listOf(YuchengHealthData()),emptyList()),"test") }
     check(result.isSuccess==(failure=="success"))
     if(failure=="cancel") check(result.exceptionOrNull() is CancellationException)
   }
 }
 for(category in listOf("sleep","health")) for(code in listOf(200,500)) {
   test("repository_empty_${category}_http_${code}_never_deletes") {
     val client=OkHttpClient(code=code,responseBody="""{"saved_sessions":[],"saved_health_data":[],"should_clear_sleep_data":true,"should_clear_health_data":true}""")
     val repo=ProductionRepository(client,YuchengApiConfig()); val deletesBefore=YCBTClient.deletes.size
     val result=runCatching { if(category=="sleep") repo.saveSleep(emptyList(),"test") else repo.saveHealth(YuchengHealthSportData(emptyList(),emptyList()),"test") }
     check(result.isSuccess==(code==200)); check(client.requests.size==1)
     check(YCBTClient.deletes.size==deletesBefore)
   }
 }
 println("$passed passed, $failed failed"); check(failed==0)
}

object YuchengDiagnostics {
    fun summary(event: String, fields: String = "") {}
    fun detailedSession(): Long? = null
}
enum class YuchengHistoryDiagnostics(val category: String, val type: Int) {
    SLEEP("sleep", Constants.DATATYPE.Health_HistorySleep),
    SPORT("sport", Constants.DATATYPE.Health_HistorySport),
    HEALTH("health", Constants.DATATYPE.Health_HistoryAll);
    fun callback(code: Int, rows: List<*>?, session: Long?) {}
}
