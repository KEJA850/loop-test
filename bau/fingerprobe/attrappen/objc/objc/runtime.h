// Attrappe, siehe Foundation.h im Ordner daneben.
#pragma once
typedef struct verfahren *Method;
Method *class_copyMethodList(Class klasse, unsigned int *anzahl);
SEL method_getName(Method eines);
