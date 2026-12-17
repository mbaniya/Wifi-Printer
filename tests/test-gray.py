"""Read the shared encoder's output with the system CUPS decoder."""
import ctypes as c
import os, pathlib, subprocess, tempfile
P,I=c.c_void_p,c.c_int
cups=c.CDLL("libcups.so.2")
cups.cupsRasterOpen.restype=P
cups.cupsRasterReadHeader2.argtypes=[P,P]
cups.cupsRasterReadPixels.argtypes=[P,P,I]
cups.cupsRasterClose.argtypes=[P]
with tempfile.TemporaryDirectory() as tmp:
    lib=tmp+'/libprint.so'
    subprocess.run(['c++','-shared','-fPIC','-std=c++17','ios/Driver/PrintDriver.cpp',
                    'ios/Driver/brlaser/job.cc','ios/Driver/brlaser/line.cc','-o',lib],check=True)
    driver=c.CDLL(lib)
    driver.pc_job_create.restype=P
    driver.pc_job_gray.argtypes=[P,c.c_char_p,c.c_size_t,I,I,I,I,I,I]
    driver.pc_job_finish.argtypes=[P]
    for apple in [0,1]:
        path=tmp+'/job'
        job=driver.pc_job_create(os.fsencode(path))
        width,height=259,525
        a=bytes(i%256 for i in range(width))
        b=bytes([255])*128+bytes([0])*130+b'\x12'
        pages=[a*260+b*265,(a+b)*262+a]
        for page in pages:
            assert not driver.pc_job_gray(job,page,len(page)-1,width,height,300,0,apple,2)
            assert driver.pc_job_gray(job,page,len(page),width,height,300,0,apple,2)
        assert driver.pc_job_finish(job)
        with open(path,'rb') as f:
            r=cups.cupsRasterOpen(f.fileno(),0)
            header=(c.c_uint*449)()
            for page in pages:
                assert cups.cupsRasterReadHeader2(r,header)
                assert (header[93],header[94],header[98],header[100])==(width,height,width,18)
                data=c.create_string_buffer(len(page))
                assert cups.cupsRasterReadPixels(r,data,len(page))==len(page)
                assert data.raw==page
            assert not cups.cupsRasterReadHeader2(r,header)
            cups.cupsRasterClose(r)
print("PASS: CUPS decoded both PWG and URF pages byte for byte")
