/**
 * main.c
 */
#include <stdint.h>
#include <stdbool.h>
#include "driverlib/gpio.h"
#include "inc/hw_memmap.h"
#include "inc/hw_types.h"
#include "driverlib/debug.h"
#include "driverlib/sysctl.h"
#include "driverlib/adc.h"

uint32_t ui32ADC0Value[1];
volatile uint32_t ui32PotOut;

void hardware_init (void) {
	
	SysCtlClockSet(SYSCTL_SYSDIV_5|SYSCTL_USE_PLL|SYSCTL_OSC_MAIN|SYSCTL_XTAL_16MHZ);

    SysCtlPeripheralEnable(SYSCTL_PERIPH_ADC0);
    SysCtlPeripheralEnable(SYSCTL_PERIPH_GPIOE);
    GPIOPinTypeADC(GPIO_PORTE_BASE, GPIO_PIN_3);
    ADCSequenceConfigure(ADC0_BASE, 1, ADC_TRIGGER_PROCESSOR, 0);

    ADCSequenceStepConfigure(ADC0_BASE, 1, 0, ADC_CTL_CH0|ADC_CTL_IE|ADC_CTL_END);
    ADCSequenceEnable(ADC0_BASE, 1);
}

int main(void) {

	hardware_init();

    while(1) {
		ADCIntClear(ADC0_BASE, 1); // add breakpoint here
		ADCProcessorTrigger(ADC0_BASE, 1);
		while(!ADCIntStatus(ADC0_BASE, 1, false));
		// In debugger, watch ui32PotOut to see ADC value (pause & play to see values in breakpoint)
		ADCSequenceDataGet(ADC0_BASE, 1, ui32ADC0Value);
		ui32PotOut = ui32ADC0Value[0];
    }
}
