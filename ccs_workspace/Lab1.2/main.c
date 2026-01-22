/*
 * main.c
 * Laboratory Experiment 1.1
 *
 * Created on: Jan 15, 2026
 */

//------------------------------------------
// TivaWare Header Files
//------------------------------------------
#include <stdint.h>
#include <stdbool.h>

#include "inc/hw_types.h"
#include "inc/hw_memmap.h"
#include "driverlib/sysctl.h"
#include "driverlib/gpio.h"
#include "inc/hw_ints.h"
#include "driverlib/interrupt.h"
#include "driverlib/timer.h"
#include <time.h>

//----------------------------------------
// Prototypes
//----------------------------------------
void hardware_init(void);

//---------------------------------------------------------------------------
// main()
//---------------------------------------------------------------------------
void main(void)
{
    hardware_init();                         // init hardware
    while (1)
    {
        // ---------------- Read inputs ----------------
        uint8_t in = 0;
        in |= (GPIOPinRead(GPIO_PORTA_BASE, GPIO_PIN_7)) ? 0x80 : 0x00;
        in |= (GPIOPinRead(GPIO_PORTA_BASE, GPIO_PIN_6)) ? 0x40 : 0x00;
        in |= (GPIOPinRead(GPIO_PORTA_BASE, GPIO_PIN_5)) ? 0x20 : 0x00;
        in |= (GPIOPinRead(GPIO_PORTA_BASE, GPIO_PIN_4)) ? 0x10 : 0x00;
        in |= (GPIOPinRead(GPIO_PORTA_BASE, GPIO_PIN_3)) ? 0x08 : 0x00;
        in |= (GPIOPinRead(GPIO_PORTB_BASE, GPIO_PIN_5)) ? 0x04 : 0x00;
        in |= (GPIOPinRead(GPIO_PORTB_BASE, GPIO_PIN_4)) ? 0x02 : 0x00;
        in |= (GPIOPinRead(GPIO_PORTB_BASE, GPIO_PIN_3)) ? 0x01 : 0x00;

        // ---------------- Decode ----------------
        uint8_t opcode = (in >> 6) & 0x03;
        uint8_t opr1   = (in >> 3) & 0x07;
        uint8_t opr2   =  in & 0x07;
        uint8_t out    = 0;

        // ---------------- Execute ----------------
        switch (opcode)
        {
            case 0:
                out = in;
                break;

            case 1:
                out = (opcode << 6) | ((opr1 + opr2) & 0x3F);
                break;

            case 2:
                out = (opcode << 6) | ((opr1 - opr2) & 0x3F);
                break;

            case 3:
                out = (opcode << 6) | ((opr1 * opr2) & 0x3F);
                break;
        }

        // ---------------- Correct LED Mapping ----------------
        uint8_t portE_val = 0;
        uint8_t portD_val = 0;

        // Port E mapping
        portE_val |= (out & 0x80) ? GPIO_PIN_4 : 0;  // Out7 -> PE4
        portE_val |= (out & 0x40) ? GPIO_PIN_3 : 0;  // Out6 -> PE3
        portE_val |= (out & 0x04) ? GPIO_PIN_2 : 0;  // Out2 -> PE2
        portE_val |= (out & 0x02) ? GPIO_PIN_1 : 0;  // Out1 -> PE1
        portE_val |= (out & 0x01) ? GPIO_PIN_0 : 0;  // Out0 -> PE0

        // Port D mapping
        portD_val |= (out & 0x20) ? GPIO_PIN_2 : 0;  // Out5 -> PD2
        portD_val |= (out & 0x10) ? GPIO_PIN_1 : 0;  // Out4 -> PD1
        portD_val |= (out & 0x08) ? GPIO_PIN_0 : 0;  // Out3 -> PD0

        // ---------------- Write to LEDs ----------------
        GPIOPinWrite(GPIO_PORTE_BASE,
                     GPIO_PIN_4 | GPIO_PIN_3 | GPIO_PIN_2 | GPIO_PIN_1 | GPIO_PIN_0,
                     portE_val);

        GPIOPinWrite(GPIO_PORTD_BASE,
                     GPIO_PIN_2 | GPIO_PIN_1 | GPIO_PIN_0,
                     portD_val);
    }
}

//---------------------------------------------------------------------------
// hardware_init()
//
// inits GPIO pins for toggling the LED
//---------------------------------------------------------------------------
void hardware_init(void)
{

    //Set CPU Clock to 40MHz. 400MHz PLL/2 = 200 DIV 5 = 40MHz
    SysCtlClockSet(SYSCTL_SYSDIV_5|SYSCTL_USE_PLL|SYSCTL_XTAL_16MHZ|SYSCTL_OSC_MAIN);

    // ADD Tiva-C GPIO setup - enables port
    SysCtlPeripheralEnable(SYSCTL_PERIPH_GPIOA);
    SysCtlPeripheralEnable(SYSCTL_PERIPH_GPIOB);
    SysCtlPeripheralEnable(SYSCTL_PERIPH_GPIOD);
    SysCtlPeripheralEnable(SYSCTL_PERIPH_GPIOE);

    GPIOPinTypeGPIOInput(GPIO_PORTA_BASE, GPIO_PIN_7 | GPIO_PIN_6 | GPIO_PIN_5 | GPIO_PIN_4 | GPIO_PIN_3);
    GPIOPinTypeGPIOInput(GPIO_PORTB_BASE, GPIO_PIN_5 | GPIO_PIN_4 | GPIO_PIN_3);

    GPIOPinTypeGPIOOutput(GPIO_PORTE_BASE, GPIO_PIN_0 | GPIO_PIN_1 | GPIO_PIN_2 | GPIO_PIN_3 | GPIO_PIN_4);
    GPIOPinTypeGPIOOutput(GPIO_PORTD_BASE, GPIO_PIN_0 | GPIO_PIN_1 | GPIO_PIN_2);
    GPIOPadConfigSet(GPIO_PORTA_BASE, GPIO_PIN_7 | GPIO_PIN_6 | GPIO_PIN_5 | GPIO_PIN_4 | GPIO_PIN_3, GPIO_STRENGTH_2MA, GPIO_PIN_TYPE_STD_WPD);
    GPIOPadConfigSet(GPIO_PORTB_BASE, GPIO_PIN_5 | GPIO_PIN_4 | GPIO_PIN_3, GPIO_STRENGTH_2MA, GPIO_PIN_TYPE_STD_WPD);
}
