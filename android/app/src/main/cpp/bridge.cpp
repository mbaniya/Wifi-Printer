#include <jni.h>
#include "PrintDriver.h"
extern "C" JNIEXPORT jlong JNICALL Java_org_wifiprinter_mobile_Brother_open(JNIEnv* e,jclass,jstring p) {
  const char* s=e->GetStringUTFChars(p,nullptr); if(!s)return 0;
  auto h=pc_job_create(s);e->ReleaseStringUTFChars(p,s);return reinterpret_cast<jlong>(h);
}
extern "C" JNIEXPORT jboolean JNICALL Java_org_wifiprinter_mobile_Brother_page(JNIEnv* e,jclass,jlong h,jbyteArray a,jint rows,jint stride,jint dpi,jint paper,jboolean economy) {
  auto p=e->GetByteArrayElements(a,nullptr);if(!p)return false;
  int ok=pc_job_add_page(reinterpret_cast<pc_job*>(h),reinterpret_cast<uint8_t*>(p),e->GetArrayLength(a),rows,stride,dpi,paper,economy);e->ReleaseByteArrayElements(a,p,JNI_ABORT);return ok;
}
extern "C" JNIEXPORT jboolean JNICALL Java_org_wifiprinter_mobile_Brother_finish(JNIEnv*,jclass,jlong h) {return pc_job_finish(reinterpret_cast<pc_job*>(h));}
extern "C" JNIEXPORT void JNICALL Java_org_wifiprinter_mobile_Brother_cancel(JNIEnv*,jclass,jlong h) {pc_job_cancel(reinterpret_cast<pc_job*>(h));}

extern "C" JNIEXPORT jboolean JNICALL Java_org_wifiprinter_mobile_Brother_gray(JNIEnv* e,jclass,jlong h,jbyteArray a,jint w,jint height,jint paper,jboolean apple,jint total) {
  auto p=e->GetByteArrayElements(a,nullptr); if(!p) return false;
  int ok=pc_job_gray(reinterpret_cast<pc_job*>(h),reinterpret_cast<uint8_t*>(p),e->GetArrayLength(a),w,height,300,paper,apple,total);
  e->ReleaseByteArrayElements(a,p,JNI_ABORT);
  return ok;
}
