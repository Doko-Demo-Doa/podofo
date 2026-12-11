#ifdef __OBJC__
#import <Foundation/Foundation.h>

//! Project version number for PoDoFo.
FOUNDATION_EXPORT double PoDoFoVersionNumber;

//! Project version string for PoDoFo.
FOUNDATION_EXPORT const unsigned char PoDoFoVersionString[];

#import "PoDoFoError.h"
#import "PoDoFoPermission.h"
#import "PoDoFoTextEntry.h"
#import "PoDoFoFont.h"
#import "PoDoFoImage.h"
#import "PoDoFoPage.h"
#import "PoDoFoPainter.h"
#import "PoDoFoField.h"
#import "PoDoFoAnnotation.h"
#import "PoDoFoOutlineItem.h"
#import "PoDoFoSignatureContents.h"
#import "PoDoFoSignature.h"
#import "PoDoFoDocument.h"
#import "PoDoFoWrapper.h"
#elif defined(__cplusplus)
#include "podofo_cxx.h"
#endif
