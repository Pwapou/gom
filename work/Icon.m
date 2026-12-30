#import <Foundation/Foundation.h>
#import <ImageIO/ImageIO.h>
#import "Mark.h"
int main(int argc,char **argv){@autoreleasepool{
 int n=atoi(argv[1]);
 CGColorSpaceRef s=CGColorSpaceCreateDeviceRGB();
 CGContextRef c=CGBitmapContextCreate(NULL,n,n,8,0,s,(CGBitmapInfo)kCGImageAlphaPremultipliedLast);
 CGContextTranslateCTM(c,0,n);CGContextScaleCTM(c,n/100.,-n/100.);
 CGPathRef path=CGPathCreateWithRoundedRect(CGRectMake(4,4,92,92),21,21,NULL);
 CGContextAddPath(c,path); CGContextClip(c);
 CGContextSetRGBFillColor(c,.91,.73,.55,1);CGContextFillRect(c,CGRectMake(0,0,100,100));
 CGContextTranslateCTM(c,10,10);CGContextScaleCTM(c,.80,.80);bear(c,YES,n<=32);
 CGImageDestinationRef d=CGImageDestinationCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:@(argv[2])],CFSTR("public.png"),1,NULL);
 CGImageDestinationAddImage(d,CGBitmapContextCreateImage(c),NULL);return !CGImageDestinationFinalize(d);
}}
